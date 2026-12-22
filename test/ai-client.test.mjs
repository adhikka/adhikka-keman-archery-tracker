import test from 'node:test';
import assert from 'node:assert/strict';
import {
  MAX_PAYLOAD_BYTES,
  TrackerInsightError,
  createTrackerInsightClient,
} from '../public/js/ai-client.js';
import { CSV_COLUMNS } from '../public/js/csv-sanitizer.js';

const HEADER = CSV_COLUMNS.join(',');
const SAMPLE_ROW = `${HEADER}\narc-1,2026-12-22,traditional_archery,laminated Turkish bow / Allawn Archery | thumb-draw,total_score,100,pts,logged,false,"api_key=AIzaSyDummySecretValue123456789 host 192.168.1.9:8080"`;

test('requestTrackerInsight sanitizes CSV before sending to POST /api/tracker-insight', async () => {
  let capturedUrl = '';
  let capturedBody = null;

  const client = createTrackerInsightClient({
    defaultFetch: async (url, init) => {
      capturedUrl = url;
      capturedBody = JSON.parse(init.body);
      return new Response(
        JSON.stringify({ insight: 'Tren skor meningkat stabil.', model: 'gemini-2.5-flash', redactedCount: 2 }),
        { status: 200, headers: { 'Content-Type': 'application/json' } },
      );
    },
  });

  const result = await client.requestTrackerInsight({ csv: SAMPLE_ROW, focus: 'rilis' });
  assert.equal(capturedUrl, '/api/tracker-insight');
  assert.doesNotMatch(capturedBody.csv, /AIzaSyDummySecretValue/);
  assert.doesNotMatch(capturedBody.csv, /192\.168\.1\.9:8080/);
  assert.equal(capturedBody.clientMeta.sanitized, true);
  assert.equal(result.insight, 'Tren skor meningkat stabil.');
});

test('requestTrackerInsight prevents double-submit while a request is in flight', async () => {
  let resolveFetch;
  const pendingFetch = new Promise((resolve) => {
    resolveFetch = resolve;
  });

  const client = createTrackerInsightClient({
    defaultFetch: async () => pendingFetch,
  });

  const firstCall = client.requestTrackerInsight({ csv: SAMPLE_ROW });
  assert.equal(client.isRequestInFlight(), true);

  await assert.rejects(
    () => client.requestTrackerInsight({ csv: SAMPLE_ROW }),
    (err) => err instanceof TrackerInsightError && err.code === 'IN_FLIGHT',
  );

  resolveFetch(
    new Response(JSON.stringify({ insight: 'Selesai' }), {
      status: 200,
      headers: { 'Content-Type': 'application/json' },
    }),
  );

  const firstResult = await firstCall;
  assert.equal(firstResult.insight, 'Selesai');
  assert.equal(client.isRequestInFlight(), false);
});

test('requestTrackerInsight aborts on timeout using AbortController', async () => {
  const client = createTrackerInsightClient({
    defaultTimeoutMs: 40,
    defaultFetch: async (_url, init) => new Promise((_resolve, reject) => {
      init.signal.addEventListener('abort', () => {
        const err = new Error('The operation was aborted.');
        err.name = 'AbortError';
        reject(err);
      });
    }),
  });

  await assert.rejects(
    () => client.requestTrackerInsight({ csv: SAMPLE_ROW }),
    (err) => err instanceof TrackerInsightError && err.code === 'TIMEOUT',
  );
});

test('requestTrackerInsight maps 429, 5xx, and network errors cleanly', async () => {
  const client429 = createTrackerInsightClient({
    defaultFetch: async () => new Response(
      JSON.stringify({ error: 'Terlalu banyak permintaan.' }),
      { status: 429, headers: { 'Content-Type': 'application/json', 'Retry-After': '12' } },
    ),
  });
  await assert.rejects(
    () => client429.requestTrackerInsight({ csv: SAMPLE_ROW }),
    (err) => err.code === 'RATE_LIMITED' && err.status === 429 && err.retryAfterSeconds === 12,
  );

  const client503 = createTrackerInsightClient({
    defaultFetch: async () => new Response(
      JSON.stringify({ error: 'Server sibuk.' }),
      { status: 503, headers: { 'Content-Type': 'application/json' } },
    ),
  });
  await assert.rejects(
    () => client503.requestTrackerInsight({ csv: SAMPLE_ROW }),
    (err) => err.code === 'SERVER_ERROR' && err.status === 503,
  );

  const clientNet = createTrackerInsightClient({
    defaultFetch: async () => {
      throw new TypeError('Failed to fetch');
    },
  });
  await assert.rejects(
    () => clientNet.requestTrackerInsight({ csv: SAMPLE_ROW }),
    (err) => err.code === 'NETWORK_ERROR',
  );
});

test('requestTrackerInsight rejects payloads larger than 256 KB client-side', async () => {
  let fetchCalled = false;
  const client = createTrackerInsightClient({
    defaultFetch: async () => {
      fetchCalled = true;
      return new Response('{}', { status: 200 });
    },
  });

  const oversizedCsv = `${HEADER}\narc-big,2026-12-22,traditional_archery,bow,total_score,10,pts,logged,true,${'x'.repeat(MAX_PAYLOAD_BYTES + 1024)}`;
  await assert.rejects(
    () => client.requestTrackerInsight({ csv: oversizedCsv }),
    (err) => err.code === 'PAYLOAD_TOO_LARGE' && err.status === 413,
  );
  assert.equal(fetchCalled, false);
});
