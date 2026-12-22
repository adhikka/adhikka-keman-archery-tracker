import test from 'node:test';
import assert from 'node:assert/strict';
import http from 'node:http';
import {
  MAX_PAYLOAD_BYTES,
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
