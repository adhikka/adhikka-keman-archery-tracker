import test from 'node:test';
import assert from 'node:assert/strict';
import { createServer } from '../server/index.mjs';
import { MOCK_MODEL_NAME } from '../server/tracker-insight-route.mjs';
import { CSV_COLUMNS } from '../public/js/csv-sanitizer.js';

const SAMPLE_CSV = `${CSV_COLUMNS.join(',')}\narc-1,2026-12-27,traditional_archery,laminated Turkish bow / Allawn Archery | thumb-draw,total_score,96,pts,logged,true,"rilis stabil"`;

function listen(server) {
  return new Promise((resolve) => {
    server.listen(0, '127.0.0.1', () => {
      const addr = server.address();
      resolve({
        baseUrl: `http://127.0.0.1:${addr.port}`,
        close: () => new Promise((done) => server.close(done)),
      });
    });
  });
}

test('createServer in API_ONLY=true mode exposes health and mock insight, blocks web UI, and enforces RATE_LIMIT_MAX', async () => {
  const server = createServer({
    env: {
      API_ONLY: 'true',
      AI_INSIGHT_MOCK: 'true',
      RATE_LIMIT_MAX: '2',
      RATE_LIMIT_WINDOW_MS: '60000',
    },
  });
  const srv = await listen(server);
  try {
    const healthRes = await fetch(`${srv.baseUrl}/api/health`);
    assert.equal(healthRes.status, 200);
    assert.deepEqual(await healthRes.json(), {
      ok: true,
      mode: 'api-only',
      mockEnabled: true,
      aiConfigured: false,
    });

    const headHealth = await fetch(`${srv.baseUrl}/api/health`, { method: 'HEAD' });
    assert.equal(headHealth.status, 200);
    assert.equal(await headHealth.text(), '');

    const rootRes = await fetch(`${srv.baseUrl}/`);
    assert.equal(rootRes.status, 404);

    const sampleRes = await fetch(`${srv.baseUrl}/sample-archery-log.csv`);
    assert.equal(sampleRes.status, 404);

    const badHealthMethod = await fetch(`${srv.baseUrl}/api/health`, { method: 'POST' });
    assert.equal(badHealthMethod.status, 405);

    const sendInsight = () => fetch(`${srv.baseUrl}/api/tracker-insight`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ csv: SAMPLE_CSV }),
    });

    const r1 = await sendInsight();
    assert.equal(r1.status, 200);
    const data1 = await r1.json();
    assert.equal(data1.model, MOCK_MODEL_NAME);

    const r2 = await sendInsight();
    assert.equal(r2.status, 200);

    const r3 = await sendInsight();
    assert.equal(r3.status, 429);
    assert.ok(Number.parseInt(r3.headers.get('retry-after') || '0', 10) >= 1);
  } finally {
    await srv.close();
  }
});

test('createServer in default full mode serves Web UI, sample CSV, and health metadata', async () => {
  const server = createServer({ env: {} });
  const srv = await listen(server);
  try {
    const healthRes = await fetch(`${srv.baseUrl}/api/health`);
    assert.equal(healthRes.status, 200);
    assert.deepEqual(await healthRes.json(), {
      ok: true,
      mode: 'full',
      mockEnabled: false,
      aiConfigured: false,
    });

    const rootRes = await fetch(`${srv.baseUrl}/`);
    assert.equal(rootRes.status, 200);
    assert.match(rootRes.headers.get('content-type') || '', /text\/html/);
    assert.match(await rootRes.text(), /Keman Tracker/);

    const sampleRes = await fetch(`${srv.baseUrl}/sample-archery-log.csv`);
    assert.equal(sampleRes.status, 200);
    assert.match(sampleRes.headers.get('content-type') || '', /text\/csv/);
    assert.match(await sampleRes.text(), /entry_id,date_wib/);

    const malformedRes = await fetch(`${srv.baseUrl}/%E0%A4%A`);
    assert.equal(malformedRes.status, 400);
  } finally {
    await srv.close();
  }
});
