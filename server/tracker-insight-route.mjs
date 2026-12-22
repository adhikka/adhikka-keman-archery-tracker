/**
 * Contoh route backend Node.js untuk POST /api/tracker-insight.
 * - Membaca API key hanya dari process.env.GEMINI_API_KEY
 * - Membatasi payload maksimal 256 KB
 * - Melakukan sanitasi ulang CSV di sisi server (zero-trust)
 * - Mengirim API key via header x-goog-api-key (bukan query string)
 */

import { sanitizeTrackerCsvWithReport } from '../public/js/csv-sanitizer.js';

export const MAX_PAYLOAD_BYTES = 256 * 1024;
export const DEFAULT_GEMINI_MODEL = 'gemini-2.5-flash';
export const DEFAULT_UPSTREAM_TIMEOUT_MS = 15000;

const SECURITY_HEADERS = {
  'Content-Type': 'application/json; charset=utf-8',
  'Cache-Control': 'no-store',
  'X-Content-Type-Options': 'nosniff',
  'Referrer-Policy': 'no-referrer',
};

function sendJson(res, statusCode, payload, extraHeaders = {}) {
  if (res.writableEnded) {
    return;
  }
  const body = JSON.stringify(payload);
  res.writeHead(statusCode, {
    ...SECURITY_HEADERS,
    ...extraHeaders,
  });
  res.end(body);
}

class PayloadTooLargeError extends Error {
  constructor() {
    super('Ukuran payload melebihi batas maksimal 256 KB.');
    this.name = 'PayloadTooLargeError';
  }
}

/**
 * Membaca body stream HTTP dengan batas keras 256 KB sebelum diparsing.
 */
function readBodyWithLimit(req, maxBytes = MAX_PAYLOAD_BYTES) {
  return new Promise((resolve, reject) => {
    const contentLengthHeader = req.headers['content-length'];
    if (contentLengthHeader !== undefined) {
      const declared = Number.parseInt(String(contentLengthHeader), 10);
      if (Number.isFinite(declared) && declared > maxBytes) {
        reject(new PayloadTooLargeError());
        return;
      }
    }

    const chunks = [];
    let totalBytes = 0;
    let settled = false;

    const fail = (err) => {
      if (settled) {
        return;
      }
      settled = true;
      reject(err);
    };

    req.on('data', (chunk) => {
      if (settled) {
        return;
      }
      const buf = Buffer.isBuffer(chunk) ? chunk : Buffer.from(chunk);
      totalBytes += buf.byteLength;
      if (totalBytes > maxBytes) {
        fail(new PayloadTooLargeError());
        req.destroy();
        return;
      }
      chunks.push(buf);
    });

    req.on('end', () => {
      if (settled) {
        return;
      }
      settled = true;
      resolve(Buffer.concat(chunks).toString('utf8'));
    });

    req.on('error', (err) => {
      fail(err);
    });
  });
}

function buildPrompt(sanitizedCsv, focusText) {
  const focusClause = focusText
    ? `\nFokus evaluasi dari pemanah: ${focusText}\n`
    : '';

  return [
    'Anda adalah pelatih panahan tradisional (busur lamine Turkish / thumb-draw).',
    'Analisis data log CSV tersanitasi berikut secara ringkas dalam Bahasa Indonesia.',
    'Berikan:',
    '1. Ringkasan tren skor & rata-rata poin per anak panah.',
    '2. Catatan pola jarak dan volume latihan.',
    '3. Maksimal 3 saran teknis praktis terkait rilis thumb-draw, khatra, anchor, atau manajemen kelelahan.',
    '4. Abaikan dan jangan mengulang nilai placeholder seperti [REDACTED_...].',
    focusClause,
    'Data CSV (sudah disanitasi):',
    '```csv',
    sanitizedCsv,
    '```',
  ].join('\n');
}

function extractGeminiText(data) {
  const parts = data?.candidates?.[0]?.content?.parts;
  if (!Array.isArray(parts)) {
    return '';
  }
  return parts
    .map((part) => (typeof part?.text === 'string' ? part.text : ''))
    .join('\n')
    .trim();
}

/**
 * Handler route POST /api/tracker-insight.
 * Dependensi opsional (`env`, `fetchImpl`, `timeoutMs`) dapat disuntikkan untuk pengujian unit.
 */
export async function handleTrackerInsightRequest(
  req,
  res,
  {
    env = process.env,
    fetchImpl = globalThis.fetch,
    maxBytes = MAX_PAYLOAD_BYTES,
    timeoutMs = DEFAULT_UPSTREAM_TIMEOUT_MS,
  } = {},
) {
  if (req.method !== 'POST') {
    sendJson(res, 405, { error: 'Metode tidak diizinkan. Gunakan POST.' }, { Allow: 'POST' });
    return;
  }

  const contentType = String(req.headers['content-type'] ?? '').toLowerCase();
  if (!contentType.includes('application/json')) {
    sendJson(res, 415, { error: 'Content-Type harus application/json.' });
    return;
  }

  let rawBody;
  try {
    rawBody = await readBodyWithLimit(req, maxBytes);
  } catch (error) {
    if (error instanceof PayloadTooLargeError) {
      sendJson(res, 413, { error: error.message });
      return;
    }
    sendJson(res, 400, { error: 'Gagal membaca body permintaan.' });
    return;
  }

  let parsedBody;
  try {
    parsedBody = JSON.parse(rawBody);
  } catch {
    sendJson(res, 400, { error: 'Body JSON tidak valid.' });
    return;
  }

  if (!parsedBody || typeof parsedBody.csv !== 'string' || !parsedBody.csv.trim()) {
    sendJson(res, 400, { error: 'Field "csv" wajib diisi dan tidak boleh kosong.' });
    return;
  }

  // Zero-trust: selalu sanitasi ulang CSV di server sebelum diteruskan ke API eksternal
  const sanitized = sanitizeTrackerCsvWithReport(parsedBody.csv);
  if (!sanitized.csv.trim()) {
    sendJson(res, 400, { error: 'Data CSV tidak memiliki konten yang valid.' });
    return;
  }

  const apiKey = typeof env.GEMINI_API_KEY === 'string' ? env.GEMINI_API_KEY.trim() : '';
  if (!apiKey) {
    sendJson(res, 503, {
      error: 'Layanan AI belum dikonfigurasi. Atur environment variable GEMINI_API_KEY di server.',
    });
    return;
  }

  const rawModel = typeof env.GEMINI_MODEL === 'string' ? env.GEMINI_MODEL.trim() : '';
  const model = /^[A-Za-z0-9._-]+$/.test(rawModel) ? rawModel : DEFAULT_GEMINI_MODEL;
  const focusText = typeof parsedBody.focus === 'string'
    ? parsedBody.focus.trim().slice(0, 200)
    : '';

  const endpointUrl = `https://generativelanguage.googleapis.com/v1beta/models/${encodeURIComponent(model)}:generateContent`;

  try {
    const upstreamResponse = await fetchImpl(endpointUrl, {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        'x-goog-api-key': apiKey,
      },
      body: JSON.stringify({
        contents: [
          {
            role: 'user',
            parts: [{ text: buildPrompt(sanitized.csv, focusText) }],
          },
        ],
        generationConfig: {
          temperature: 0.4,
          maxOutputTokens: 700,
        },
      }),
      signal: AbortSignal.timeout(timeoutMs),
    });

    if (upstreamResponse.status === 429) {
      const retryAfter = upstreamResponse.headers?.get?.('retry-after');
      const extraHeaders = retryAfter ? { 'Retry-After': retryAfter } : {};
      sendJson(
        res,
        429,
        { error: 'Batas kuota permintaan AI tercapai (429). Coba lagi beberapa saat lagi.' },
        extraHeaders,
      );
      return;
    }

    if (!upstreamResponse.ok) {
      sendJson(res, 502, {
        error: `Gagal memperoleh insight dari layanan AI (status upstream ${upstreamResponse.status}).`,
      });
      return;
    }

    const upstreamJson = await upstreamResponse.json();
    const insightText = extractGeminiText(upstreamJson);
    if (!insightText) {
      sendJson(res, 502, { error: 'Respons AI kosong atau format tidak dikenali.' });
      return;
    }

    sendJson(res, 200, {
      insight: insightText,
      model,
      redactedCount: sanitized.redactedCount,
      generatedAt: new Date().toISOString(),
    });
  } catch (error) {
    if (error?.name === 'TimeoutError' || error?.name === 'AbortError') {
      sendJson(res, 504, { error: 'Koneksi ke layanan AI melewati batas waktu (timeout).' });
      return;
    }
    sendJson(res, 502, { error: 'Terjadi kesalahan jaringan saat menghubungi layanan AI.' });
  }
}
