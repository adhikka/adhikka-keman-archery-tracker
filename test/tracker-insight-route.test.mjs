import test from 'node:test';
import assert from 'node:assert/strict';
import http from 'node:http';
import {
  MAX_PAYLOAD_BYTES,
  MOCK_MODEL_NAME,
  createRateLimiter,
  extractClientIp,
  handleTrackerInsightRequest,
} from '../server/tracker-insight-route.mjs';
import { CSV_COLUMNS } from '../public/js/csv-sanitizer.js';

const HEADER = CSV_COLUMNS.join(',');
const DIRTY_CSV = `${HEADER}\narc-1,2026-12-22,traditional_archery,bow | thumb-draw,total_score,88,pts,logged,false,"password=secretpass ip 10.2.3.4:8080"`;

function startTestServer(deps = {}) {
  return new Promise((resolve) => {
    const server = http.createServer((req, res) => {
      handleTrackerInsightRequest(req, res, deps);
    });
    server.listen(0, '127.0.0.1', () => {
      const addr = server.address();
      resolve({
        server,
        url: `http://127.0.0.1:${addr.port}/api/tracker-insight`,
        close: () => new Promise((done) => server.close(done)),
      });
    });
  });
}

test('route enforces POST method (405) and JSON content type (415)', async () => {
  const srv = await startTestServer({ env: {} });
  try {
    const getRes = await fetch(srv.url, { method: 'GET' });
    assert.equal(getRes.status, 405);

    const textRes = await fetch(srv.url, {
      method: 'POST',
      headers: { 'Content-Type': 'text/plain' },
      body: 'hello',
    });
    assert.equal(textRes.status, 415);
  } finally {
    await srv.close();
  }
});

test('route enforces 256 KB payload limit with HTTP 413', async () => {
  const srv = await startTestServer({ env: { GEMINI_API_KEY: 'test-only-key' } });
  try {
    const oversized = JSON.stringify({ csv: 'a'.repeat(MAX_PAYLOAD_BYTES + 2048) });
    const res = await fetch(srv.url, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: oversized,
    });
    assert.equal(res.status, 413);
  } finally {
    await srv.close();
  }
});

test('route returns 503 when GEMINI_API_KEY is missing', async () => {
  const srv = await startTestServer({ env: {} });
  try {
    const res = await fetch(srv.url, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ csv: DIRTY_CSV }),
    });
    assert.equal(res.status, 503);
    const data = await res.json();
    assert.match(data.error, /GEMINI_API_KEY/);
  } finally {
    await srv.close();
  }
});

test('route re-sanitizes CSV server-side and passes GEMINI_API_KEY via header (not URL)', async () => {
  let upstreamUrl = '';
  let upstreamHeaders = null;
  let upstreamBodyText = '';

  const srv = await startTestServer({
    env: { GEMINI_API_KEY: 'env-placeholder-not-real', GEMINI_MODEL: 'gemini-2.5-flash' },
    fetchImpl: async (url, init) => {
      upstreamUrl = url;
      upstreamHeaders = init.headers;
      upstreamBodyText = init.body;
      return new Response(
        JSON.stringify({
          candidates: [
            {
              content: {
                parts: [{ text: '1. Rata-rata bagus.\n2. Jaga tempo rilis thumb-draw.' }],
              },
            },
          ],
        }),
        { status: 200, headers: { 'Content-Type': 'application/json' } },
      );
    },
  });

  try {
    const res = await fetch(srv.url, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ csv: DIRTY_CSV, focus: 'tempo rilis' }),
    });
    assert.equal(res.status, 200);
    const data = await res.json();
    assert.match(data.insight, /Rata-rata bagus/);
    assert.ok(data.redactedCount >= 2);

    assert.doesNotMatch(upstreamUrl, /key=/, 'API key tidak boleh ada di query string URL');
    assert.equal(upstreamHeaders['x-goog-api-key'], 'env-placeholder-not-real');
    assert.doesNotMatch(upstreamBodyText, /secretpass/);
    assert.doesNotMatch(upstreamBodyText, /10\.2\.3\.4:8080/);
  } finally {
    await srv.close();
  }
});

test('route forwards upstream 429 with Retry-After and maps upstream 500 to 502', async () => {
  const srv429 = await startTestServer({
    env: { GEMINI_API_KEY: 'env-placeholder-not-real' },
    fetchImpl: async () => new Response('rate limit', { status: 429, headers: { 'Retry-After': '30' } }),
  });
  try {
    const res = await fetch(srv429.url, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ csv: DIRTY_CSV }),
    });
    assert.equal(res.status, 429);
    assert.equal(res.headers.get('retry-after'), '30');
  } finally {
    await srv429.close();
  }

  const srv500 = await startTestServer({
    env: { GEMINI_API_KEY: 'env-placeholder-not-real' },
    fetchImpl: async () => new Response('boom', { status: 500 }),
  });
  try {
    const res = await fetch(srv500.url, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ csv: DIRTY_CSV }),
    });
    assert.equal(res.status, 502);
  } finally {
    await srv500.close();
  }
});

test('AI_INSIGHT_MOCK=true overrides GEMINI_API_KEY, sanitizes input, and still enforces 256 KB limit', async () => {
  let upstreamCalled = false;
  const srv = await startTestServer({
    env: { AI_INSIGHT_MOCK: 'true', GEMINI_API_KEY: 'should-not-be-used' },
    fetchImpl: async () => {
      upstreamCalled = true;
      return new Response('should not call upstream', { status: 500 });
    },
  });
  try {
    const okRes = await fetch(srv.url, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ csv: DIRTY_CSV, focus: 'rilis password=hiddenpass' }),
    });
    assert.equal(okRes.status, 200);
    const data = await okRes.json();
    assert.equal(data.model, MOCK_MODEL_NAME);
    assert.match(data.insight, /\[MODE MOCK/);
    assert.match(data.insight, /1 sesi/);
    assert.match(data.insight, /88 pts/);
    assert.doesNotMatch(data.insight, /hiddenpass/);
    assert.ok(data.redactedCount >= 2);
    assert.equal(upstreamCalled, false);

    const bigRes = await fetch(srv.url, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ csv: 'x'.repeat(MAX_PAYLOAD_BYTES + 1024) }),
    });
    assert.equal(bigRes.status, 413);
  } finally {
    await srv.close();
  }
});

test('extractClientIp respects Fly-Client-IP and X-Forwarded-For only when TRUST_PROXY=true', () => {
  const req = {
    headers: {
      'fly-client-ip': '203.0.113.10',
      'x-forwarded-for': '198.51.100.7, 10.0.0.1',
    },
    socket: { remoteAddress: '::ffff:127.0.0.1' },
  };
  assert.equal(extractClientIp(req, { trustProxy: false }), '127.0.0.1');
  assert.equal(extractClientIp(req, { trustProxy: true }), '203.0.113.10');

  const xffOnly = {
    headers: { 'x-forwarded-for': '198.51.100.7, 10.0.0.1' },
    socket: { remoteAddress: '::ffff:127.0.0.1' },
  };
  assert.equal(extractClientIp(xffOnly, { trustProxy: true }), '198.51.100.7');
});

test('rateLimiter returns 429 with Retry-After and isolates buckets per IP with TRUST_PROXY', async () => {
  let fakeTime = 1_000_000;
  const limiter = createRateLimiter({
    maxRequests: 2,
    windowMs: 60_000,
    now: () => fakeTime,
  });

  const srvTrusted = await startTestServer({
    env: { AI_INSIGHT_MOCK: 'true', TRUST_PROXY: 'true' },
    rateLimiter: limiter,
  });
  try {
    const postFrom = (ip) => fetch(srvTrusted.url, {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        'X-Forwarded-For': ip,
      },
      body: JSON.stringify({ csv: DIRTY_CSV }),
    });

    const r1 = await postFrom('198.51.100.1');
    const r2 = await postFrom('198.51.100.1');
    const r3 = await postFrom('198.51.100.1');
    assert.equal(r1.status, 200);
    assert.equal(r2.status, 200);
    assert.equal(r3.status, 429);
    assert.equal(r3.headers.get('retry-after'), '60');
    assert.equal(r3.headers.get('x-ratelimit-remaining'), '0');

    // IP berbeda tetap mendapat kuota sendiri
    const otherIp = await postFrom('198.51.100.2');
    assert.equal(otherIp.status, 200);

    // Setelah jendela waktu berlalu, kuota di-reset
    fakeTime += 60_001;
    const afterWindow = await postFrom('198.51.100.1');
    assert.equal(afterWindow.status, 200);
  } finally {
    await srvTrusted.close();
  }

  // TRUST_PROXY=false mengabaikan header X-Forwarded-For yang dipalsukan
  const untrustedLimiter = createRateLimiter({ maxRequests: 1, windowMs: 60_000 });
  const srvUntrusted = await startTestServer({
    env: { AI_INSIGHT_MOCK: 'true', TRUST_PROXY: 'false' },
    rateLimiter: untrustedLimiter,
  });
  try {
    const first = await fetch(srvUntrusted.url, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json', 'X-Forwarded-For': '198.51.100.10' },
      body: JSON.stringify({ csv: DIRTY_CSV }),
    });
    const spoofed = await fetch(srvUntrusted.url, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json', 'X-Forwarded-For': '198.51.100.11' },
      body: JSON.stringify({ csv: DIRTY_CSV }),
    });
    assert.equal(first.status, 200);
    assert.equal(spoofed.status, 429);
  } finally {
    await srvUntrusted.close();
  }
});
