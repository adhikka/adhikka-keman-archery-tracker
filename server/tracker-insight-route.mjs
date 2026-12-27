/**
 * Contoh route backend Node.js untuk POST /api/tracker-insight.
 * - Membaca API key hanya dari process.env.GEMINI_API_KEY
 * - Membatasi payload maksimal 256 KB
 * - Melakukan sanitasi ulang CSV di sisi server (zero-trust)
 * - Mengirim API key via header x-goog-api-key (bukan query string)
 */

import {
  importCsvToEntries,
  sanitizeText,
  sanitizeTrackerCsvWithReport,
} from '../public/js/csv-sanitizer.js';

export const MAX_PAYLOAD_BYTES = 256 * 1024;
export const DEFAULT_GEMINI_MODEL = 'gemini-2.5-flash';
export const DEFAULT_UPSTREAM_TIMEOUT_MS = 15000;
export const DEFAULT_RATE_LIMIT_MAX = 15;
export const DEFAULT_RATE_LIMIT_WINDOW_MS = 60_000;
export const MOCK_MODEL_NAME = 'mock-local-v1';

export function parseBoolEnv(value, fallback = false) {
  if (value === undefined || value === null || String(value).trim() === '') {
    return fallback;
  }
  const normalized = String(value).trim().toLowerCase();
  if (normalized === '1' || normalized === 'true' || normalized === 'yes' || normalized === 'on') {
    return true;
  }
  if (normalized === '0' || normalized === 'false' || normalized === 'no' || normalized === 'off') {
    return false;
  }
  return fallback;
}

export function parsePositiveIntEnv(value, fallback) {
  const parsed = Number.parseInt(String(value ?? ''), 10);
  return Number.isFinite(parsed) && parsed > 0 ? parsed : fallback;
}

function normalizeIp(raw) {
  const trimmed = String(raw ?? '').trim();
  if (!trimmed) {
    return '';
  }
  return trimmed.startsWith('::ffff:') ? trimmed.slice(7) : trimmed;
}

export function extractClientIp(req, { trustProxy = false } = {}) {
  if (trustProxy) {
    const flyHeader = req.headers?.['fly-client-ip'];
    const flyIp = normalizeIp(Array.isArray(flyHeader) ? flyHeader[0] : flyHeader);
    if (flyIp) {
      return flyIp;
    }

    const xffHeader = req.headers?.['x-forwarded-for'];
    const xffRaw = Array.isArray(xffHeader) ? xffHeader[0] : xffHeader;
    if (typeof xffRaw === 'string' && xffRaw.trim()) {
      const firstHop = normalizeIp(xffRaw.split(',')[0]);
      if (firstHop) {
        return firstHop;
      }
    }
  }

  return normalizeIp(req.socket?.remoteAddress) || 'unknown';
}

/**
 * In-memory fixed-window per-IP rate limiter dengan pembersihan entri kedaluwarsa & batas ukuran map.
 */
export function createRateLimiter({
  maxRequests = DEFAULT_RATE_LIMIT_MAX,
  windowMs = DEFAULT_RATE_LIMIT_WINDOW_MS,
  now = () => Date.now(),
  maxEntries = 5000,
} = {}) {
  const store = new Map();

  return {
    check(key) {
      const currentNow = now();
      const bucketKey = String(key || 'unknown');
      let entry = store.get(bucketKey);

      if (entry && entry.resetAt <= currentNow) {
        store.delete(bucketKey);
        entry = undefined;
      }

      if (!entry) {
        if (store.size >= maxEntries) {
          for (const [k, v] of store) {
            if (v.resetAt <= currentNow) {
              store.delete(k);
            }
          }
          if (store.size >= maxEntries) {
            const oldestKey = store.keys().next().value;
            if (oldestKey !== undefined) {
              store.delete(oldestKey);
            }
          }
        }

        store.set(bucketKey, { count: 1, resetAt: currentNow + windowMs });
        return {
          allowed: true,
          remaining: Math.max(0, maxRequests - 1),
          retryAfterSeconds: 0,
          limit: maxRequests,
        };
      }

      if (entry.count >= maxRequests) {
        return {
          allowed: false,
          remaining: 0,
          retryAfterSeconds: Math.max(1, Math.ceil((entry.resetAt - currentNow) / 1000)),
          limit: maxRequests,
        };
      }

      entry.count += 1;
      return {
        allowed: true,
        remaining: Math.max(0, maxRequests - entry.count),
        retryAfterSeconds: 0,
        limit: maxRequests,
      };
    },
  };
}

export function buildMockInsight(sanitizedCsv, focusText = '') {
  const focusLine = focusText ? `\n- Fokus evaluasi diterima: ${focusText}` : '';
  const reminder =
    '\nCatatan: Hapus atau set AI_INSIGHT_MOCK=false dan atur GEMINI_API_KEY di environment server untuk mengaktifkan analisis Gemini langsung.';

  try {
    const { entries } = importCsvToEntries(sanitizedCsv);
    if (entries.length > 0) {
      const totalArrows = entries.reduce((sum, item) => sum + Number(item.arrowCount || 0), 0);
      const totalScore = entries.reduce((sum, item) => sum + Number(item.totalScore || 0), 0);
      const avgPerArrow = totalArrows > 0 ? (totalScore / totalArrows).toFixed(2) : '0.00';
      const sortedDates = entries
        .map((item) => item.dateWib)
        .filter(Boolean)
        .sort((a, b) => a.localeCompare(b));
      const dateRange = sortedDates.length > 1
        ? `${sortedDates[0]} s.d. ${sortedDates[sortedDates.length - 1]}`
        : (sortedDates[0] || '-');

      return [
        '[MODE MOCK — AI_INSIGHT_MOCK=true]',
        'Konektivitas mobile/web ke POST /api/tracker-insight berhasil diverifikasi.',
        `- Ringkasan data tersanitasi: ${entries.length} sesi (${dateRange})`,
        `- Volume & skor: ${totalArrows} anak panah, total skor ${totalScore} pts (rata-rata ${avgPerArrow} pts/panah)${focusLine}`,
        reminder,
      ].join('\n');
    }
  } catch {
    // Fallback untuk CSV minimal non-10-kolom saat uji konektivitas
  }

  const lines = String(sanitizedCsv ?? '')
    .split(/\r?\n/)
    .filter((line) => line.trim().length > 0);
  const dataRowCount = Math.max(0, lines.length - 1);

  return [
    '[MODE MOCK — AI_INSIGHT_MOCK=true]',
    'Konektivitas mobile/web ke POST /api/tracker-insight berhasil diverifikasi.',
    `- Baris data CSV tersanitasi yang diterima: ${dataRowCount}${focusLine}`,
    reminder,
  ].join('\n');
}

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
 * Dependensi opsional (`env`, `fetchImpl`, `timeoutMs`, `rateLimiter`) dapat disuntikkan untuk pengujian unit.
 */
export async function handleTrackerInsightRequest(
  req,
  res,
  {
    env = process.env,
    fetchImpl = globalThis.fetch,
    maxBytes = MAX_PAYLOAD_BYTES,
    timeoutMs = DEFAULT_UPSTREAM_TIMEOUT_MS,
    rateLimiter = null,
  } = {},
) {
  if (req.method !== 'POST') {
    sendJson(res, 405, { error: 'Metode tidak diizinkan. Gunakan POST.' }, { Allow: 'POST' });
    return;
  }

  let rateHeaders = {};
  if (rateLimiter) {
    const trustProxy = parseBoolEnv(env.TRUST_PROXY, false);
    const clientIp = extractClientIp(req, { trustProxy });
    const limit = rateLimiter.check(clientIp);
    rateHeaders = {
      'X-RateLimit-Limit': String(limit.limit),
      'X-RateLimit-Remaining': String(limit.remaining),
    };
    if (!limit.allowed) {
      sendJson(
        res,
        429,
        { error: 'Terlalu banyak permintaan dari IP ini (429). Coba lagi beberapa saat lagi.' },
        {
          ...rateHeaders,
          'Retry-After': String(limit.retryAfterSeconds),
        },
      );
      return;
    }
  }

  const contentType = String(req.headers['content-type'] ?? '').toLowerCase();
  if (!contentType.includes('application/json')) {
    sendJson(res, 415, { error: 'Content-Type harus application/json.' }, rateHeaders);
    return;
  }

  let rawBody;
  try {
    rawBody = await readBodyWithLimit(req, maxBytes);
  } catch (error) {
    if (error instanceof PayloadTooLargeError) {
      sendJson(res, 413, { error: error.message }, rateHeaders);
      return;
    }
    sendJson(res, 400, { error: 'Gagal membaca body permintaan.' }, rateHeaders);
    return;
  }

  let parsedBody;
  try {
    parsedBody = JSON.parse(rawBody);
  } catch {
    sendJson(res, 400, { error: 'Body JSON tidak valid.' }, rateHeaders);
    return;
  }

  if (!parsedBody || typeof parsedBody.csv !== 'string' || !parsedBody.csv.trim()) {
    sendJson(res, 400, { error: 'Field "csv" wajib diisi dan tidak boleh kosong.' }, rateHeaders);
    return;
  }

  // Zero-trust: selalu sanitasi ulang CSV di server sebelum diproses atau diteruskan ke API eksternal
  const sanitized = sanitizeTrackerCsvWithReport(parsedBody.csv);
  if (!sanitized.csv.trim()) {
    sendJson(res, 400, { error: 'Data CSV tidak memiliki konten yang valid.' }, rateHeaders);
    return;
  }

  const rawFocus = typeof parsedBody.focus === 'string'
    ? parsedBody.focus.trim().slice(0, 200)
    : '';
  const cleanFocus = sanitizeText(rawFocus).value;

  // Mode mock opt-in selalu mengesampingkan GEMINI_API_KEY hingga dihapus/diubah ke false
  if (parseBoolEnv(env.AI_INSIGHT_MOCK, false)) {
    sendJson(
      res,
      200,
      {
        insight: buildMockInsight(sanitized.csv, cleanFocus),
        model: MOCK_MODEL_NAME,
        redactedCount: sanitized.redactedCount,
        generatedAt: new Date().toISOString(),
      },
      rateHeaders,
    );
    return;
  }

  const apiKey = typeof env.GEMINI_API_KEY === 'string' ? env.GEMINI_API_KEY.trim() : '';
  if (!apiKey) {
    sendJson(
      res,
      503,
      {
        error: 'Layanan AI belum dikonfigurasi. Atur environment variable GEMINI_API_KEY di server.',
      },
      rateHeaders,
    );
    return;
  }

  const rawModel = typeof env.GEMINI_MODEL === 'string' ? env.GEMINI_MODEL.trim() : '';
  const model = /^[A-Za-z0-9._-]+$/.test(rawModel) ? rawModel : DEFAULT_GEMINI_MODEL;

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
            parts: [{ text: buildPrompt(sanitized.csv, cleanFocus) }],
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
      const extraHeaders = retryAfter
        ? { ...rateHeaders, 'Retry-After': retryAfter }
        : rateHeaders;
      sendJson(
        res,
        429,
        { error: 'Batas kuota permintaan AI tercapai (429). Coba lagi beberapa saat lagi.' },
        extraHeaders,
      );
      return;
    }

    if (!upstreamResponse.ok) {
      sendJson(
        res,
        502,
        {
          error: `Gagal memperoleh insight dari layanan AI (status upstream ${upstreamResponse.status}).`,
        },
        rateHeaders,
      );
      return;
    }

    const upstreamJson = await upstreamResponse.json();
    const insightText = extractGeminiText(upstreamJson);
    if (!insightText) {
      sendJson(res, 502, { error: 'Respons AI kosong atau format tidak dikenali.' }, rateHeaders);
      return;
    }

    sendJson(
      res,
      200,
      {
        insight: insightText,
        model,
        redactedCount: sanitized.redactedCount,
        generatedAt: new Date().toISOString(),
      },
      rateHeaders,
    );
  } catch (error) {
    if (error?.name === 'TimeoutError' || error?.name === 'AbortError') {
      sendJson(res, 504, { error: 'Koneksi ke layanan AI melewati batas waktu (timeout).' }, rateHeaders);
      return;
    }
    sendJson(res, 502, { error: 'Terjadi kesalahan jaringan saat menghubungi layanan AI.' }, rateHeaders);
  }
}
