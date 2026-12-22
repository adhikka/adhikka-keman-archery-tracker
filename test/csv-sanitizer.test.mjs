import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs/promises';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import {
  CSV_COLUMNS,
  exportEntriesToSanitizedCsv,
  importCsvToEntries,
  parseCsv,
  sanitizeText,
  sanitizeTrackerCsv,
  sanitizeTrackerCsvWithReport,
} from '../public/js/csv-sanitizer.js';

const __filename = fileURLToPath(import.meta.url);
const __dirname = path.dirname(__filename);
const SAMPLE_CSV_PATH = path.resolve(__dirname, '..', 'data', 'sample-archery-log.csv');

test('sanitizeText masks IP/port, host:port, tokens, passwords, secrets, and api_key without breaking time', () => {
  const dirty = [
    'Pukul 14:30 latihan.',
    'Target host 192.168.10.22:8080 dan 10.0.0.5',
    'IPv6 [2001:db8::1]:8443 dan fe80::1',
    'Service localhost:3000 serta api.internal.local:5432',
    'url https://archer:superpass@example.invalid:8443/log',
    'Authorization: Bearer eyJhbGciOiJIUzI1NiJ9.eyJzdWIiOiIxMjM0NTY3ODkwIn0.abcDEF123456',
    'api_key=AIzaSyDummyKeyForUnitTesting123456789',
    'password="my-very-secret-password"',
    'secret: top_secret_value_99',
    'token=ghp_1234567890abcdefghijklmnop',
  ].join(' | ');

  const result = sanitizeText(dirty);
  assert.ok(result.redactedCount >= 9);
  assert.match(result.value, /14:30/, 'Jam normal tidak boleh disamarkan');
  assert.doesNotMatch(result.value, /192\.168\.10\.22/);
  assert.doesNotMatch(result.value, /10\.0\.0\.5/);
  assert.doesNotMatch(result.value, /2001:db8::1/);
  assert.doesNotMatch(result.value, /localhost:3000/);
  assert.doesNotMatch(result.value, /api\.internal\.local:5432/);
  assert.doesNotMatch(result.value, /superpass/);
  assert.doesNotMatch(result.value, /AIzaSyDummyKey/);
  assert.doesNotMatch(result.value, /my-very-secret-password/);
  assert.doesNotMatch(result.value, /top_secret_value_99/);
  assert.doesNotMatch(result.value, /ghp_1234567890/);
});

test('sanitizeTrackerCsv forces sanitized_flag=true and protects against formula injection', () => {
  const header = CSV_COLUMNS.join(',');
  const row = [
    'arc-20261222-test1',
    '2026-12-22',
    'traditional_archery',
    'laminated Turkish bow / Allawn Archery | thumb-draw',
    'total_score',
    '120',
    'pts',
    'logged',
    'false',
    '"=SUM(A1:A2) api_key=sk-dummy1234567890abcdef host 127.0.0.1:9000"',
  ].join(',');

  const cleaned = sanitizeTrackerCsv(`${header}\n${row}`);
  const parsed = parseCsv(cleaned);
  assert.deepEqual(parsed[0], [...CSV_COLUMNS]);
  assert.equal(parsed[1][8], 'true', 'sanitized_flag wajib menjadi true');
  assert.ok(parsed[1][9].startsWith("'="), 'formula injection harus dinetralkan');
  assert.doesNotMatch(parsed[1][9], /sk-dummy1234567890/);
  assert.doesNotMatch(parsed[1][9], /127\.0\.0\.1:9000/);
});

test('export/import CSV round-trip preserves session fields cleanly', () => {
  const sourceEntries = [
    {
      id: 'arc-20261222-rt01',
      dateWib: '2026-12-22',
      bow: 'laminated Turkish bow / Allawn Archery',
      drawLength: '28"',
      technique: 'thumb-draw',
      distanceM: 18,
      arrowCount: 12,
      totalScore: 97,
      status: 'logged',
      sanitizedFlag: true,
      notes: 'Rilis bersih, anchor rahang stabil, tanpa torque.',
    },
  ];

  const report = exportEntriesToSanitizedCsv(sourceEntries);
  assert.equal(report.redactedCount, 0);
  const imported = importCsvToEntries(report.csv);
  assert.equal(imported.entries.length, 1);

  const item = imported.entries[0];
  assert.equal(item.id, 'arc-20261222-rt01');
  assert.equal(item.dateWib, '2026-12-22');
  assert.equal(item.bow, 'laminated Turkish bow / Allawn Archery');
  assert.equal(item.drawLength, '28"');
  assert.equal(item.technique, 'thumb-draw');
  assert.equal(item.distanceM, 18);
  assert.equal(item.arrowCount, 12);
  assert.equal(item.totalScore, 97);
  assert.equal(item.notes, 'Rilis bersih, anchor rahang stabil, tanpa torque.');
});

test('importCsvToEntries rejects CSV missing required columns', () => {
  assert.throws(
    () => importCsvToEntries('id,date,score\n1,2026-12-22,100'),
    /Kolom CSV wajib tidak lengkap/,
  );
});

test('sample-archery-log.csv follows exact 10-column schema and contains no sensitive patterns', async () => {
  const sampleCsv = await fs.readFile(SAMPLE_CSV_PATH, 'utf8');
  const parsed = parseCsv(sampleCsv);
  assert.deepEqual(parsed[0], [...CSV_COLUMNS]);

  const sanitizedReport = sanitizeTrackerCsvWithReport(sampleCsv);
  assert.equal(sanitizedReport.redactedCount, 0, 'Data contoh harus benar-benar bersih tanpa IP/host/kredensial');

  const imported = importCsvToEntries(sampleCsv);
  assert.equal(imported.entries.length, 3);
  for (const entry of imported.entries) {
    assert.equal(entry.bow, 'laminated Turkish bow / Allawn Archery');
    assert.equal(entry.drawLength, '28"');
    assert.equal(entry.technique, 'thumb-draw');
    assert.ok(entry.arrowCount > 0);
    assert.ok(entry.totalScore >= 0);
  }
});

test('sanitizeText is strictly idempotent across repeated passes', () => {
  const firstPass = sanitizeText('cek host 192.168.1.5:8080 api_key=sk-test1234567890abcdef password=rahasia');
  assert.equal(firstPass.redactedCount, 3);
  assert.equal(firstPass.value, 'cek host [REDACTED_IP_PORT] api_key=[REDACTED_API_KEY] password=[REDACTED_PASSWORD]');

  const secondPass = sanitizeText(firstPass.value);
  assert.equal(secondPass.redactedCount, 0);
  assert.equal(secondPass.value, firstPass.value);

  const exportReport = exportEntriesToSanitizedCsv([
    {
      id: 'arc-20261223-idem',
      dateWib: '2026-12-23',
      bow: 'laminated Turkish bow / Allawn Archery',
      drawLength: '28"',
      technique: 'thumb-draw',
      distanceM: 18,
      arrowCount: 6,
      totalScore: 48,
      notes: firstPass.value,
    },
  ]);
  assert.equal(exportReport.redactedCount, 0);
  assert.doesNotMatch(exportReport.csv, /\]\]/);
});
