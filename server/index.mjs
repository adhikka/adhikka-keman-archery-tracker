/**
 * Server lokal ringan tanpa dependensi eksternal (Node.js ESM).
 * Menyajikan frontend dari ./public, data contoh dari ./data, dan route POST /api/tracker-insight.
 */

import http from 'node:http';
import fs from 'node:fs/promises';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import {
  DEFAULT_RATE_LIMIT_MAX,
  DEFAULT_RATE_LIMIT_WINDOW_MS,
  createRateLimiter,
  handleTrackerInsightRequest,
  parseBoolEnv,
  parsePositiveIntEnv,
} from './tracker-insight-route.mjs';

const __filename = fileURLToPath(import.meta.url);
const __dirname = path.dirname(__filename);
const ROOT_DIR = path.resolve(__dirname, '..');
const PUBLIC_DIR = path.join(ROOT_DIR, 'public');
const SAMPLE_CSV_PATH = path.join(ROOT_DIR, 'data', 'sample-archery-log.csv');

const MIME_TYPES = {
  '.html': 'text/html; charset=utf-8',
  '.css': 'text/css; charset=utf-8',
  '.js': 'text/javascript; charset=utf-8',
  '.mjs': 'text/javascript; charset=utf-8',
  '.json': 'application/json; charset=utf-8',
  '.csv': 'text/csv; charset=utf-8',
  '.svg': 'image/svg+xml',
  '.png': 'image/png',
  '.ico': 'image/x-icon',
};

const BASE_SECURITY_HEADERS = {
  'X-Content-Type-Options': 'nosniff',
  'X-Frame-Options': 'DENY',
  'Referrer-Policy': 'no-referrer',
};

const HTML_CSP = [
  "default-src 'self'",
  "script-src 'self'",
  "style-src 'self' https://fonts.googleapis.com",
  "font-src 'self' https://fonts.gstatic.com",
  "img-src 'self' data:",
  "connect-src 'self'",
  "base-uri 'self'",
  "form-action 'self'",
].join('; ');

function isPathInside(parentDir, targetPath) {
  const relative = path.relative(parentDir, targetPath);
  return relative === '' || (!relative.startsWith('..') && !path.isAbsolute(relative));
}

async function serveFile(req, res, filePath, contentType, extraHeaders = {}) {
  try {
    const content = await fs.readFile(filePath);
    res.writeHead(200, {
      ...BASE_SECURITY_HEADERS,
      'Content-Type': contentType,
      ...extraHeaders,
    });
    res.end(req.method === 'HEAD' ? undefined : content);
  } catch (error) {
    if (error?.code === 'ENOENT' || error?.code === 'EISDIR') {
      res.writeHead(404, { ...BASE_SECURITY_HEADERS, 'Content-Type': 'text/plain; charset=utf-8' });
      res.end(req.method === 'HEAD' ? undefined : '404 Not Found');
      return;
    }
    res.writeHead(500, { ...BASE_SECURITY_HEADERS, 'Content-Type': 'text/plain; charset=utf-8' });
    res.end(req.method === 'HEAD' ? undefined : '500 Internal Server Error');
  }
}

export function createServer({
  env = process.env,
  fetchImpl = globalThis.fetch,
  rateLimiter,
} = {}) {
  const apiOnly = parseBoolEnv(env.API_ONLY, false);
  const mockEnabled = parseBoolEnv(env.AI_INSIGHT_MOCK, false);
  const aiConfigured = Boolean(typeof env.GEMINI_API_KEY === 'string' && env.GEMINI_API_KEY.trim());

  const effectiveRateLimiter = rateLimiter !== undefined
    ? rateLimiter
    : (String(env.RATE_LIMIT_MAX ?? '').trim() === '0'
      ? null
      : createRateLimiter({
        maxRequests: parsePositiveIntEnv(env.RATE_LIMIT_MAX, DEFAULT_RATE_LIMIT_MAX),
        windowMs: parsePositiveIntEnv(env.RATE_LIMIT_WINDOW_MS, DEFAULT_RATE_LIMIT_WINDOW_MS),
      }));

  return http.createServer(async (req, res) => {
    const urlObj = new URL(req.url || '/', 'http://127.0.0.1');
    let pathname;
    try {
      pathname = decodeURIComponent(urlObj.pathname);
    } catch {
      res.writeHead(400, {
        ...BASE_SECURITY_HEADERS,
        'Content-Type': 'application/json; charset=utf-8',
        'Cache-Control': 'no-store',
      });
      res.end(JSON.stringify({ error: 'Malformed URL path.' }));
      return;
    }

    if (pathname === '/api/health') {
      if (req.method !== 'GET' && req.method !== 'HEAD') {
        res.writeHead(405, {
          ...BASE_SECURITY_HEADERS,
          Allow: 'GET, HEAD',
          'Content-Type': 'application/json; charset=utf-8',
          'Cache-Control': 'no-store',
        });
        res.end(JSON.stringify({ error: 'Metode tidak diizinkan. Gunakan GET atau HEAD.' }));
        return;
      }

      res.writeHead(200, {
        ...BASE_SECURITY_HEADERS,
        'Content-Type': 'application/json; charset=utf-8',
        'Cache-Control': 'no-store',
      });
      res.end(
        req.method === 'HEAD'
          ? undefined
          : JSON.stringify({
            ok: true,
            mode: apiOnly ? 'api-only' : 'full',
            mockEnabled,
            aiConfigured,
          }),
      );
      return;
    }

    if (pathname === '/api/tracker-insight') {
      await handleTrackerInsightRequest(req, res, {
        env,
        fetchImpl,
        rateLimiter: effectiveRateLimiter,
      });
      return;
    }

    if (apiOnly) {
      res.writeHead(404, {
        ...BASE_SECURITY_HEADERS,
        'Content-Type': 'application/json; charset=utf-8',
        'Cache-Control': 'no-store',
      });
      res.end(
        req.method === 'HEAD'
          ? undefined
          : JSON.stringify({ error: 'Not Found (API_ONLY=true).' }),
      );
      return;
    }

    if (req.method !== 'GET' && req.method !== 'HEAD') {
      res.writeHead(405, {
        ...BASE_SECURITY_HEADERS,
        Allow: 'GET, HEAD',
        'Content-Type': 'text/plain; charset=utf-8',
      });
      res.end('405 Method Not Allowed');
      return;
    }

    if (pathname === '/sample-archery-log.csv') {
      await serveFile(req, res, SAMPLE_CSV_PATH, 'text/csv; charset=utf-8', {
        'Cache-Control': 'no-cache',
      });
      return;
    }

    const relativeRequestPath = pathname === '/' ? 'index.html' : pathname.replace(/^\/+/, '');
    const resolvedPath = path.resolve(PUBLIC_DIR, relativeRequestPath);

    if (!isPathInside(PUBLIC_DIR, resolvedPath)) {
      res.writeHead(403, { ...BASE_SECURITY_HEADERS, 'Content-Type': 'text/plain; charset=utf-8' });
      res.end(req.method === 'HEAD' ? undefined : '403 Forbidden');
      return;
    }

    const ext = path.extname(resolvedPath).toLowerCase();
    const contentType = MIME_TYPES[ext] || 'application/octet-stream';
    const extraHeaders = ext === '.html' ? { 'Content-Security-Policy': HTML_CSP } : {};
    await serveFile(req, res, resolvedPath, contentType, extraHeaders);
  });
}

// Jalankan server hanya jika file ini dieksekusi langsung
if (process.argv[1] && path.resolve(process.argv[1]) === __filename) {
  const port = Number.parseInt(process.env.PORT || '3000', 10) || 3000;
  const host = process.env.HOST || '127.0.0.1';
  const apiOnly = parseBoolEnv(process.env.API_ONLY, false);
  const mockEnabled = parseBoolEnv(process.env.AI_INSIGHT_MOCK, false);
  const server = createServer();

  server.listen(port, host, () => {
    console.log(
      `Keman Archery Tracker berjalan di http://${host}:${port} (mode: ${apiOnly ? 'api-only' : 'full'})`,
    );
    if (mockEnabled) {
      console.log('Info: AI_INSIGHT_MOCK=true aktif (POST /api/tracker-insight mengembalikan respons mock lokal).');
    } else if (!process.env.GEMINI_API_KEY) {
      console.log('Info: GEMINI_API_KEY belum diset (endpoint AI akan mengembalikan HTTP 503 hingga env tersedia).');
    }
  });

  const shutdown = (signal) => {
    console.log(`Menerima ${signal}, menutup server dengan aman...`);
    const forceTimer = setTimeout(() => {
      process.exit(0);
    }, 5000);
    forceTimer.unref();
    server.close(() => {
      clearTimeout(forceTimer);
      process.exit(0);
    });
  };

  process.on('SIGTERM', () => shutdown('SIGTERM'));
  process.on('SIGINT', () => shutdown('SIGINT'));
}
