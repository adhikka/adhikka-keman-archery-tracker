/**
 * Modul CSV & Sanitasi untuk Tracker Panahan Tradisional.
 * Dapat digunakan langsung di browser (ES Module) maupun Node.js.
 */

export const CSV_COLUMNS = Object.freeze([
  'entry_id',
  'date_wib',
  'module',
  'title',
  'metric_name',
  'metric_value',
  'unit',
  'status',
  'sanitized_flag',
  'notes',
]);

export const DEFAULT_MODULE = 'traditional_archery';

export const DEFAULT_EQUIPMENT = Object.freeze({
  bow: 'laminated Turkish bow / Allawn Archery',
  drawLength: '28"',
  technique: 'thumb-draw',
});

const ALREADY_REDACTED_RE = /^\[REDACTED_[A-Z0-9_]+\]$/;

/**
 * Mengembalikan tanggal hari ini dalam zona waktu WIB (Asia/Jakarta), format YYYY-MM-DD.
 */
export function getTodayWib(date = new Date()) {
  const formatter = new Intl.DateTimeFormat('en-CA', {
    timeZone: 'Asia/Jakarta',
    year: 'numeric',
    month: '2-digit',
    day: '2-digit',
  });
  return formatter.format(date);
}

/**
 * Normalisasi input draw length ke angka inci untuk disimpan di kolom metric_value.
 * Contoh: `28"` -> `28`, `28.5 in` -> `28.5`.
 */
export function parseDrawLengthInches(raw) {
  if (typeof raw === 'number' && Number.isFinite(raw)) {
    return raw;
  }
  const match = String(raw ?? '').match(/\d+(?:[.,]\d+)?/);
  if (!match) {
    return 28;
  }
  const parsed = Number.parseFloat(match[0].replace(',', '.'));
  return Number.isFinite(parsed) ? parsed : 28;
}

/**
 * Format angka inci ke tampilan standar dengan tanda kutip inci, mis. `28"`.
 */
export function formatDrawLength(raw) {
  const num = parseDrawLengthInches(raw);
  return `${Number.isInteger(num) ? num : num.toFixed(1)}"`;
}

/**
 * Menyamarkan pola sensitif (IP/port, host:port, token, password, secret, api_key, private key)
 * dari sebuah string teks.
 */
export function sanitizeText(input) {
  const source = String(input ?? '');
  if (!source) {
    return { value: '', redactedCount: 0, categories: [] };
  }

  let value = source;
  let redactedCount = 0;
  const categorySet = new Set();

  const mark = (category, replacement) => {
    redactedCount += 1;
    categorySet.add(category);
    return replacement;
  };

  // 1. Private key PEM block
  value = value.replace(
    /-----BEGIN [A-Z0-9 ]*PRIVATE KEY-----[\s\S]*?(?:-----END [A-Z0-9 ]*PRIVATE KEY-----|$)/gi,
    () => mark('private_key', '[REDACTED_PRIVATE_KEY]'),
  );

  // 2. Credentials tertanam di URL (scheme://user:pass@host)
  value = value.replace(
    /\b([a-z][a-z0-9+.-]*:\/\/)([^/\s:@]+:[^/\s@]+)@/gi,
    (_m, scheme) => `${scheme}${mark('credential', '[REDACTED_CREDENTIAL]')}@`,
  );

  // 3. Header Authorization (Bearer / Basic)
  value = value.replace(
    /\b(Bearer|Basic)\s+(?!\[REDACTED_)[A-Za-z0-9._~+/=-]{8,}/gi,
    (_m, scheme) => `${scheme} ${mark('token', '[REDACTED_TOKEN]')}`,
  );

  // 4. Key-value kredensial (api_key, token, password, secret, dll.)
  // Mendukung format: key=val, key: val, "key":"val", 'key'='val'
  value = value.replace(
    /(["']?)\b(gemini_api_key|x[-_]?api[-_]?key|api[-_]?key|apikey|client[-_]?secret|api[-_]?secret|signing[-_]?secret|private[-_]?key|access[-_]?token|refresh[-_]?token|auth[-_]?token|id[-_]?token|token|password|passwd|passphrase|pwd|secret)\b\1(\s*[:=]\s*)(?:"([^"\r\n]*)"|'([^'\r\n]*)'|([^\s,;\r\n"'}]+))/gi,
    (match, keyQuote, keyName, sep, dqVal, sqVal, bareVal) => {
      const candidate = dqVal ?? sqVal ?? bareVal ?? '';
      if (!candidate || ALREADY_REDACTED_RE.test(candidate.trim())) {
        return match;
      }

      const lowerKey = keyName.toLowerCase();
      let label = '[REDACTED_SECRET]';
      let category = 'secret';

      if (lowerKey.includes('key')) {
        label = '[REDACTED_API_KEY]';
        category = 'api_key';
      } else if (lowerKey.includes('pass') || lowerKey === 'pwd') {
        label = '[REDACTED_PASSWORD]';
        category = 'password';
      } else if (lowerKey.includes('token')) {
        label = '[REDACTED_TOKEN]';
        category = 'token';
      }

      const replacement = mark(category, label);
      if (dqVal !== undefined) {
        return `${keyQuote}${keyName}${keyQuote}${sep}"${replacement}"`;
      }
      if (sqVal !== undefined) {
        return `${keyQuote}${keyName}${keyQuote}${sep}'${replacement}'`;
      }
      return `${keyQuote}${keyName}${keyQuote}${sep}${replacement}`;
    },
  );

  // 5. Pola token/API key terkenal yang berdiri sendiri
  const tokenPatterns = [
    /\bAIza[0-9A-Za-z_-]{20,}\b/g, // Google / Gemini API key
    /\bsk-[A-Za-z0-9_-]{16,}\b/g, // OpenAI / generic sk- key
    /\b(?:ghp|gho|ghu|ghs|ghr)_[A-Za-z0-9]{20,}\b/g, // GitHub token
    /\bgithub_pat_[A-Za-z0-9_]{22,}\b/g, // GitHub fine-grained PAT
    /\bxox[baprs]-[A-Za-z0-9-]{16,}\b/g, // Slack token
    /\beyJ[A-Za-z0-9_-]{8,}\.eyJ[A-Za-z0-9_-]{8,}\.[A-Za-z0-9_-]{8,}\b/g, // JWT
    /\b(?:tok|pat)_[A-Za-z0-9_-]{12,}\b/g, // Generic prefixed token
  ];

  for (const re of tokenPatterns) {
    value = value.replace(re, (token) => {
      if (ALREADY_REDACTED_RE.test(token)) {
        return token;
      }
      return mark('token', '[REDACTED_TOKEN]');
    });
  }

  // 6. Bracketed IPv6 dengan port opsional: [2001:db8::1]:8443
  value = value.replace(
    /\[([0-9a-fA-F:]{2,39})\](?::(\d{1,5}))?/g,
    (match, addr, port) => {
      if (!addr.includes(':')) {
        return match;
      }
      if (port) {
        const portNum = Number.parseInt(port, 10);
        if (portNum >= 1 && portNum <= 65535) {
          return mark('ip_port', '[REDACTED_IP_PORT]');
        }
      }
      return mark('ip', '[REDACTED_IP]');
    },
  );

  // 7. IPv4 valid (0-255 per oktet) dengan port opsional
  value = value.replace(
    /(?<![\d.])((?:25[0-5]|2[0-4]\d|1\d\d|[1-9]?\d)(?:\.(?:25[0-5]|2[0-4]\d|1\d\d|[1-9]?\d)){3})(?::(\d{1,5}))?(?![\d.])/g,
    (match, _ip, port) => {
      if (port !== undefined) {
        const portNum = Number.parseInt(port, 10);
        if (portNum >= 1 && portNum <= 65535) {
          return mark('ip_port', '[REDACTED_IP_PORT]');
        }
      }
      return mark('ip', '[REDACTED_IP]');
    },
  );

  // 8. Hostname dengan port (mis. localhost:3000, api.internal:8080)
  // Menghindari false positive pada jam seperti 14:30 karena wajib ada huruf di host.
  value = value.replace(
    /\b((?:[a-zA-Z0-9-]+\.)+[a-zA-Z]{2,}|localhost):(\d{1,5})\b/g,
    (match, host, port) => {
      const portNum = Number.parseInt(port, 10);
      if (portNum < 1 || portNum > 65535) {
        return match;
      }
      // Jangan samarkan skema URL yang bukan port
      if (host.includes('[')) {
        return match;
      }
      return mark('host_port', '[REDACTED_HOST_PORT]');
    },
  );

  // 9. Standalone IPv6 (minimal dua titik dua agar tidak menyamakan rasio/jam)
  value = value.replace(
    /(?<![A-Za-z0-9:])(?:(?:[0-9a-fA-F]{1,4}:){7}[0-9a-fA-F]{1,4}|(?:[0-9a-fA-F]{1,4}:){1,7}:|(?:[0-9a-fA-F]{1,4}:){1,6}:[0-9a-fA-F]{1,4}|::(?:[0-9a-fA-F]{1,4}:){0,5}[0-9a-fA-F]{1,4}|fe80:(?::[0-9a-fA-F]{0,4}){1,4})(?![A-Za-z0-9:])/g,
    (match) => {
      if (match === '::') {
        return match;
      }
      return mark('ip', '[REDACTED_IP]');
    },
  );

  return {
    value,
    redactedCount,
    categories: Array.from(categorySet),
  };
}

/**
 * Mitigasi formula injection untuk Excel/Google Sheets saat CSV dibuka.
 * Angka negatif valid seperti `-5` atau `-12.5` dibiarkan utuh.
 */
export function neutralizeFormulaCell(raw) {
  const str = String(raw ?? '');
  if (!str) {
    return '';
  }
  const first = str[0];
  if (first === '=' || first === '+' || first === '@') {
    return `'${str}`;
  }
  if (first === '-' && !/^-\d+(?:[.,]\d+)?$/.test(str.trim())) {
    if (/^-[A-Za-z(]/.test(str)) {
      return `'${str}`;
    }
  }
  return str;
}

export function escapeCsvCell(raw) {
  const str = String(raw ?? '');
  if (/[",\r\n]/.test(str)) {
    return `"${str.replace(/"/g, '""')}"`;
  }
  return str;
}

/**
 * Parser CSV RFC 4180 (mendukung BOM, CRLF/LF, kutip ganda, dan multi-baris di dalam sel).
 */
export function parseCsv(csvString) {
  const text = String(csvString ?? '').replace(/^\uFEFF/, '');
  const rows = [];
  let row = [];
  let cell = '';
  let inQuotes = false;

  for (let i = 0; i < text.length; i += 1) {
    const ch = text[i];

    if (inQuotes) {
      if (ch === '"') {
        if (text[i + 1] === '"') {
          cell += '"';
          i += 1;
        } else {
          inQuotes = false;
        }
      } else {
        cell += ch;
      }
      continue;
    }

    if (ch === '"') {
      inQuotes = true;
    } else if (ch === ',') {
      row.push(cell);
      cell = '';
    } else if (ch === '\r') {
      if (text[i + 1] === '\n') {
        i += 1;
      }
      row.push(cell);
      rows.push(row);
      row = [];
      cell = '';
    } else if (ch === '\n') {
      row.push(cell);
      rows.push(row);
      row = [];
      cell = '';
    } else {
      cell += ch;
    }
  }

  if (cell.length > 0 || row.length > 0) {
    row.push(cell);
    rows.push(row);
  }

  return rows.filter((r) => !(r.length === 1 && r[0].trim() === ''));
}

export function serializeCsv(rows, columns = CSV_COLUMNS) {
  const lines = [columns.map(escapeCsvCell).join(',')];
  for (const rowObj of rows) {
    const line = columns.map((col) => escapeCsvCell(rowObj[col] ?? '')).join(',');
    lines.push(line);
  }
  return lines.join('\n');
}

/**
 * Membersihkan & menyamarkan seluruh sel CSV tracker beserta laporan jumlah pola tersamar.
 * Mengisi kolom `sanitized_flag` menjadi `true` jika kolom tersebut ada.
 */
export function sanitizeTrackerCsvWithReport(csvString) {
  const raw = String(csvString ?? '');
  if (!raw.trim()) {
    return { csv: '', redactedCount: 0, categories: [], rowCount: 0 };
  }

  const parsed = parseCsv(raw);
  if (parsed.length === 0) {
    return { csv: '', redactedCount: 0, categories: [], rowCount: 0 };
  }

  const header = parsed[0].map((col) => col.trim());
  const sanitizedFlagIdx = header.indexOf('sanitized_flag');
  const categorySet = new Set();
  let redactedCount = 0;

  // Jika tidak punya header terstruktur, lakukan sanitasi teks langsung
  if (!header.includes('entry_id') && parsed.length === 1 && header.length === 1) {
    const result = sanitizeText(raw);
    return {
      csv: result.value,
      redactedCount: result.redactedCount,
      categories: result.categories,
      rowCount: 1,
    };
  }

  const sanitizedLines = [header.map(escapeCsvCell).join(',')];

  for (let i = 1; i < parsed.length; i += 1) {
    const row = parsed[i];
    const cleanRow = header.map((_col, colIdx) => {
      if (colIdx === sanitizedFlagIdx) {
        return 'true';
      }
      const rawCell = row[colIdx] ?? '';
      const result = sanitizeText(rawCell);
      redactedCount += result.redactedCount;
      for (const cat of result.categories) {
        categorySet.add(cat);
      }
      return neutralizeFormulaCell(result.value);
    });
    sanitizedLines.push(cleanRow.map(escapeCsvCell).join(','));
  }

  return {
    csv: sanitizedLines.join('\n'),
    redactedCount,
    categories: Array.from(categorySet),
    rowCount: Math.max(0, parsed.length - 1),
  };
}

/**
 * Fungsi utama sanitasi CSV tracker sebelum diekspor atau dikirim ke endpoint AI.
 */
export function sanitizeTrackerCsv(csvString) {
  return sanitizeTrackerCsvWithReport(csvString).csv;
}

/**
 * Membuat ID sesi unik yang bersih dan aman (tanpa data pribadi).
 */
export function createEntryId(dateWib = getTodayWib()) {
  const compactDate = String(dateWib).replaceAll('-', '');
  const rand =
    typeof globalThis.crypto?.randomUUID === 'function'
      ? globalThis.crypto.randomUUID().slice(0, 8)
      : Math.random().toString(36).slice(2, 10);
  return `arc-${compactDate}-${rand}`;
}

function buildTitle(entry) {
  const bow = String(entry.bow || DEFAULT_EQUIPMENT.bow).trim();
  const technique = String(entry.technique || DEFAULT_EQUIPMENT.technique).trim();
  return `${bow} | ${technique}`;
}

function parseTitle(title) {
  const text = String(title ?? '').trim();
  if (!text) {
    return { bow: DEFAULT_EQUIPMENT.bow, technique: DEFAULT_EQUIPMENT.technique };
  }
  const parts = text.split('|').map((part) => part.trim());
  if (parts.length >= 2) {
    return {
      bow: parts[0] || DEFAULT_EQUIPMENT.bow,
      technique: parts.slice(1).join(' | ') || DEFAULT_EQUIPMENT.technique,
    };
  }
  return { bow: text, technique: DEFAULT_EQUIPMENT.technique };
}

/**
 * Mengonversi array sesi panahan menjadi baris-baris CSV sesuai skema 10 kolom.
 * Setiap sesi direpresentasikan sebagai 4 baris metrik agar lossless saat diimpor ulang.
 */
export function entriesToCsvRows(entries) {
  const rows = [];

  for (const entry of entries) {
    const entryId = entry.id || createEntryId(entry.dateWib);
    const dateWib = entry.dateWib || getTodayWib();
    const title = buildTitle(entry);
    const status = entry.status || 'logged';
    const notesResult = sanitizeText(entry.notes ?? '');
    const drawInches = parseDrawLengthInches(entry.drawLength ?? DEFAULT_EQUIPMENT.drawLength);

    rows.push({
      entry_id: entryId,
      date_wib: dateWib,
      module: DEFAULT_MODULE,
      title,
      metric_name: 'total_score',
      metric_value: String(Number(entry.totalScore ?? 0)),
      unit: 'pts',
      status,
      sanitized_flag: 'true',
      notes: notesResult.value,
    });

    rows.push({
      entry_id: entryId,
      date_wib: dateWib,
      module: DEFAULT_MODULE,
      title,
      metric_name: 'arrow_count',
      metric_value: String(Number(entry.arrowCount ?? 0)),
      unit: 'arrows',
      status,
      sanitized_flag: 'true',
      notes: '',
    });

    rows.push({
      entry_id: entryId,
      date_wib: dateWib,
      module: DEFAULT_MODULE,
      title,
      metric_name: 'distance',
      metric_value: String(Number(entry.distanceM ?? 0)),
      unit: 'm',
      status,
      sanitized_flag: 'true',
      notes: '',
    });

    rows.push({
      entry_id: entryId,
      date_wib: dateWib,
      module: DEFAULT_MODULE,
      title,
      metric_name: 'draw_length',
      metric_value: String(drawInches),
      unit: 'in',
      status,
      sanitized_flag: 'true',
      notes: '',
    });
  }

  return rows;
}

/**
 * Mengonversi array sesi panahan langsung menjadi string CSV tersanitasi.
 */
export function exportEntriesToSanitizedCsv(entries) {
  const rawCsv = serializeCsv(entriesToCsvRows(entries), CSV_COLUMNS);
  return sanitizeTrackerCsvWithReport(rawCsv);
}

/**
 * Validasi header & impor string CSV kembali menjadi array sesi panahan.
 * Mendukung CSV 4-baris-per-sesi maupun CSV 1-baris-per-sesi.
 */
export function importCsvToEntries(csvString) {
  const parsed = parseCsv(csvString);
  if (parsed.length < 2) {
    throw new Error('File CSV kosong atau tidak memiliki baris data.');
  }

  const header = parsed[0].map((col) => col.trim());
  const missingColumns = CSV_COLUMNS.filter((col) => !header.includes(col));
  if (missingColumns.length > 0) {
    throw new Error(`Kolom CSV wajib tidak lengkap: ${missingColumns.join(', ')}`);
  }

  const colIndex = Object.fromEntries(header.map((col, idx) => [col, idx]));
  const grouped = new Map();
  let redactedCount = 0;

  for (let i = 1; i < parsed.length; i += 1) {
    const row = parsed[i];
    const entryId = String(row[colIndex.entry_id] ?? '').trim();
    if (!entryId) {
      continue;
    }

    const dateWib = String(row[colIndex.date_wib] ?? '').trim() || getTodayWib();
    const title = String(row[colIndex.title] ?? '').trim();
    const metricName = String(row[colIndex.metric_name] ?? '').trim().toLowerCase();
    const metricValueRaw = String(row[colIndex.metric_value] ?? '').trim();
    const metricNum = Number.parseFloat(metricValueRaw);
    const status = String(row[colIndex.status] ?? '').trim() || 'logged';
    const rawNotes = String(row[colIndex.notes] ?? '').trim();
    const cleanNotes = sanitizeText(rawNotes);
    redactedCount += cleanNotes.redactedCount;

    if (!grouped.has(entryId)) {
      const { bow, technique } = parseTitle(title);
      const cleanBow = sanitizeText(bow);
      const cleanTechnique = sanitizeText(technique);
      redactedCount += cleanBow.redactedCount + cleanTechnique.redactedCount;

      grouped.set(entryId, {
        id: entryId,
        dateWib: /^\d{4}-\d{2}-\d{2}$/.test(dateWib) ? dateWib : getTodayWib(),
        bow: cleanBow.value,
        drawLength: DEFAULT_EQUIPMENT.drawLength,
        technique: cleanTechnique.value,
        distanceM: 18,
        arrowCount: 6,
        totalScore: 0,
        status,
        sanitizedFlag: true,
        notes: '',
        createdAt: `${/^\d{4}-\d{2}-\d{2}$/.test(dateWib) ? dateWib : getTodayWib()}T08:00:00+07:00`,
      });
    }

    const record = grouped.get(entryId);
    if (cleanNotes.value) {
      record.notes = record.notes ? `${record.notes} | ${cleanNotes.value}` : cleanNotes.value;
    }

    if (Number.isFinite(metricNum)) {
      if (metricName === 'total_score' || metricName === 'score') {
        record.totalScore = Math.max(0, metricNum);
      } else if (metricName === 'arrow_count' || metricName === 'arrows') {
        record.arrowCount = Math.max(1, Math.round(metricNum));
      } else if (metricName === 'distance' || metricName === 'distance_m') {
        record.distanceM = Math.max(1, metricNum);
      } else if (metricName === 'draw_length' || metricName === 'draw_length_in') {
        record.drawLength = formatDrawLength(metricNum);
      }
    }
  }

  return {
    entries: Array.from(grouped.values()),
    redactedCount,
  };
}
