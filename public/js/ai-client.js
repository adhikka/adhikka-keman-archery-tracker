/**
 * Klien AI Insight aman untuk endpoint POST /api/tracker-insight.
 * Fitur: sanitasi ulang CSV sebelum kirim, AbortController timeout,
 * pencegahan double-submit, batas payload 256 KB, serta penanganan 429/5xx/network error.
 */

import { sanitizeTrackerCsvWithReport } from './csv-sanitizer.js';

export const DEFAULT_INSIGHT_ENDPOINT = '/api/tracker-insight';
export const DEFAULT_TIMEOUT_MS = 15000;
export const MAX_PAYLOAD_BYTES = 256 * 1024;

export class TrackerInsightError extends Error {
  constructor(message, { code = 'UNKNOWN', status = 0, retryAfterSeconds = null, cause } = {}) {
    super(message, cause ? { cause } : undefined);
    this.name = 'TrackerInsightError';
    this.code = code;
    this.status = status;
    this.retryAfterSeconds = retryAfterSeconds;
  }
}

function getUtf8ByteLength(text) {
  return new TextEncoder().encode(text).byteLength;
}

function parseRetryAfter(headerValue) {
  if (!headerValue) {
    return null;
  }
  const asSeconds = Number.parseInt(headerValue, 10);
  if (Number.isFinite(asSeconds) && asSeconds >= 0) {
    return asSeconds;
  }
  const asDate = Date.parse(headerValue);
  if (!Number.isNaN(asDate)) {
    return Math.max(0, Math.ceil((asDate - Date.now()) / 1000));
  }
  return null;
}

async function readJsonSafely(response) {
  try {
    const contentType = response.headers?.get?.('content-type') || '';
    if (contentType.includes('application/json')) {
      return await response.json();
    }
    const text = await response.text();
    if (!text) {
      return null;
    }
    try {
      return JSON.parse(text);
    } catch {
      return { message: text.slice(0, 300) };
    }
  } catch {
    return null;
  }
}

/**
 * Factory untuk membuat klien AI Insight terisolasi (berguna untuk pengujian unit).
 */
export function createTrackerInsightClient({
  defaultEndpoint = DEFAULT_INSIGHT_ENDPOINT,
  defaultTimeoutMs = DEFAULT_TIMEOUT_MS,
  defaultFetch = (...args) => globalThis.fetch(...args),
} = {}) {
  let activeController = null;
  let inFlight = false;

  async function requestTrackerInsight(payload = {}, options = {}) {
    if (inFlight) {
      throw new TrackerInsightError(
        'Permintaan analisis AI masih berlangsung. Tunggu hingga selesai sebelum mengirim ulang.',
        { code: 'IN_FLIGHT' },
      );
    }

    const rawCsv = typeof payload === 'string' ? payload : String(payload.csv ?? '');
    if (!rawCsv.trim()) {
      throw new TrackerInsightError(
        'Data CSV masih kosong. Catat minimal satu sesi latihan terlebih dahulu.',
        { code: 'BAD_REQUEST', status: 400 },
      );
    }

    // Lapisan sanitasi di sisi klien sebelum data dikirim ke backend
    const sanitized = sanitizeTrackerCsvWithReport(rawCsv);
    const bodyObj = {
      csv: sanitized.csv,
      focus: typeof payload === 'object' && payload.focus ? String(payload.focus).slice(0, 200) : '',
      dateFilter: typeof payload === 'object' && payload.dateFilter ? String(payload.dateFilter).slice(0, 32) : 'all',
      clientMeta: {
        sanitized: true,
        redactedCount: sanitized.redactedCount,
        rowCount: sanitized.rowCount,
      },
    };

    const bodyText = JSON.stringify(bodyObj);
    const byteLength = getUtf8ByteLength(bodyText);
    if (byteLength > MAX_PAYLOAD_BYTES) {
      throw new TrackerInsightError(
        `Ukuran payload melebihi batas maksimal 256 KB (${Math.ceil(byteLength / 1024)} KB). Filter rentang tanggal yang lebih kecil.`,
        { code: 'PAYLOAD_TOO_LARGE', status: 413 },
      );
    }

    const endpoint = options.endpoint || defaultEndpoint;
    const timeoutMs = Number.isFinite(options.timeoutMs) ? options.timeoutMs : defaultTimeoutMs;
    const fetchImpl = options.fetchImpl || defaultFetch;

    const controller = new AbortController();
    let timedOut = false;
    let externalAbortListener = null;

    if (options.signal) {
      if (options.signal.aborted) {
        throw new TrackerInsightError('Permintaan analisis dibatalkan.', { code: 'CANCELLED' });
      }
      externalAbortListener = () => controller.abort();
      options.signal.addEventListener('abort', externalAbortListener, { once: true });
    }

    const timeoutId = setTimeout(() => {
      timedOut = true;
      controller.abort();
    }, timeoutMs);

    inFlight = true;
    activeController = controller;

    try {
      const response = await fetchImpl(endpoint, {
        method: 'POST',
        headers: {
          'Content-Type': 'application/json',
          Accept: 'application/json',
        },
        body: bodyText,
        signal: controller.signal,
      });

      const data = await readJsonSafely(response);

      if (!response.ok) {
        if (response.status === 429) {
          const retryAfterSeconds = parseRetryAfter(response.headers?.get?.('retry-after'));
          const waitHint = retryAfterSeconds !== null
            ? ` Coba lagi dalam ${retryAfterSeconds} detik.`
            : ' Coba lagi beberapa saat lagi.';
          throw new TrackerInsightError(
            (data?.error || 'Terlalu banyak permintaan ke layanan AI (429).') + waitHint,
            { code: 'RATE_LIMITED', status: 429, retryAfterSeconds },
          );
        }

        if (response.status === 413) {
          throw new TrackerInsightError(
            data?.error || 'Payload ditolak server karena melebihi batas maksimal 256 KB.',
            { code: 'PAYLOAD_TOO_LARGE', status: 413 },
          );
        }

        if (response.status >= 500) {
          throw new TrackerInsightError(
            data?.error || `Layanan AI sedang bermasalah (HTTP ${response.status}). Coba ulangi nanti.`,
            { code: 'SERVER_ERROR', status: response.status },
          );
        }

        throw new TrackerInsightError(
          data?.error || `Permintaan gagal diproses (HTTP ${response.status}).`,
          { code: 'BAD_REQUEST', status: response.status },
        );
      }

      return {
        insight: typeof data?.insight === 'string' ? data.insight : '',
        model: data?.model || null,
        redactedCount: Math.max(sanitized.redactedCount, Number(data?.redactedCount ?? 0)),
        payloadBytes: byteLength,
        generatedAt: data?.generatedAt || new Date().toISOString(),
      };
    } catch (error) {
      if (error instanceof TrackerInsightError) {
        throw error;
      }
      if (error?.name === 'AbortError') {
        if (timedOut) {
          throw new TrackerInsightError(
            `Permintaan analisis melebihi batas waktu (${Math.round(timeoutMs / 1000)} detik).`,
            { code: 'TIMEOUT', cause: error },
          );
        }
        throw new TrackerInsightError('Permintaan analisis dibatalkan.', {
          code: 'CANCELLED',
          cause: error,
        });
      }
      throw new TrackerInsightError(
        'Gagal terhubung ke server (kesalahan jaringan). Pastikan server lokal berjalan dan koneksi stabil.',
        { code: 'NETWORK_ERROR', cause: error },
      );
    } finally {
      clearTimeout(timeoutId);
      if (options.signal && externalAbortListener) {
        options.signal.removeEventListener('abort', externalAbortListener);
      }
      activeController = null;
      inFlight = false;
    }
  }

  return {
    requestTrackerInsight,
    isRequestInFlight: () => inFlight,
    cancelActiveRequest: () => {
      if (activeController) {
        activeController.abort();
      }
    },
  };
}

const defaultClient = createTrackerInsightClient();

/**
 * Fungsi default yang diekspor untuk memanggil POST /api/tracker-insight.
 */
export function requestTrackerInsight(payload, options) {
  return defaultClient.requestTrackerInsight(payload, options);
}

export function isInsightRequestInFlight() {
  return defaultClient.isRequestInFlight();
}

export function cancelActiveInsightRequest() {
  defaultClient.cancelActiveRequest();
}
