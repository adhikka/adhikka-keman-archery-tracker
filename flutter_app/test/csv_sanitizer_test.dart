import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:tracker/models/archery_session.dart';
import 'package:tracker/services/csv_sanitizer.dart';

void main() {
  test('sanitizeText masks IP/port, host:port, tokens, passwords, secrets, and api_key without breaking time', () {
    final dirty = <String>[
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

    final result = sanitizeText(dirty);
    expect(result.redactedCount, greaterThanOrEqualTo(9));
    expect(result.value, contains('14:30'));
    expect(result.value, isNot(contains('192.168.10.22')));
    expect(result.value, isNot(contains('10.0.0.5')));
    expect(result.value, isNot(contains('2001:db8::1')));
    expect(result.value, isNot(contains('localhost:3000')));
    expect(result.value, isNot(contains('api.internal.local:5432')));
    expect(result.value, isNot(contains('superpass')));
    expect(result.value, isNot(contains('AIzaSyDummyKey')));
    expect(result.value, isNot(contains('my-very-secret-password')));
    expect(result.value, isNot(contains('top_secret_value_99')));
    expect(result.value, isNot(contains('ghp_1234567890')));
  });

  test('sanitizeText is strictly idempotent across repeated passes', () {
    final first = sanitizeText(
      'cek host 192.168.1.5:8080 api_key=sk-test1234567890abcdef password=rahasia',
    );
    expect(first.redactedCount, equals(3));
    expect(
      first.value,
      equals(
        'cek host [REDACTED_IP_PORT] api_key=[REDACTED_API_KEY] password=[REDACTED_PASSWORD]',
      ),
    );

    final second = sanitizeText(first.value);
    expect(second.redactedCount, equals(0));
    expect(second.value, equals(first.value));
    expect(second.value, isNot(contains(']]')));
  });

  test('sanitizeText masks email addresses idempotently without breaking URL redaction', () {
    final first = sanitizeText(
      'Hubungi adhikka.keman@gmail.com atau url https://archer:rahasia@example.invalid:8443/log',
    );
    expect(first.value, contains('[REDACTED_EMAIL]'));
    expect(first.value, contains('[REDACTED_CREDENTIAL]'));
    expect(first.value, isNot(contains('adhikka.keman@gmail.com')));
    expect(first.value, isNot(contains('rahasia')));
    expect(first.categories, contains('email'));

    final second = sanitizeText(first.value);
    expect(second.redactedCount, equals(0));
    expect(second.value, equals(first.value));
  });

  test('sanitizeTrackerCsv forces sanitized_flag=true and mitigates formula injection', () {
    final header = csvColumns.join(',');
    final row = [
      'arc-20261224-test1',
      '2026-12-24',
      'traditional_archery',
      'laminated Turkish bow / Allawn Archery | thumb-draw',
      'total_score',
      '120',
      'pts',
      'logged',
      'false',
      '"=SUM(A1:A2) api_key=sk-dummy1234567890abcdef host 127.0.0.1:9000"',
    ].join(',');

    final cleaned = sanitizeTrackerCsv('$header\n$row');
    final parsed = parseCsv(cleaned);
    expect(parsed.first, equals(csvColumns));
    expect(parsed[1][8], equals('true'));
    expect(parsed[1][9].startsWith("'="), isTrue);
    expect(parsed[1][9], isNot(contains('sk-dummy1234567890')));
    expect(parsed[1][9], isNot(contains('127.0.0.1:9000')));
  });

  test('export/import CSV round-trip preserves session fields cleanly', () {
    final session = ArcherySession(
      id: 'arc-20261224-rt01',
      dateWib: '2026-12-24',
      bow: defaultBow,
      drawLength: '28"',
      technique: 'thumb-draw',
      distanceM: 18,
      arrowCount: 12,
      totalScore: 97,
      notes: 'Rilis bersih, anchor rahang stabil, tanpa torque.',
      createdAt: '2026-12-24T08:00:00+07:00',
    );

    final report = exportEntriesToSanitizedCsv(<ArcherySession>[session]);
    expect(report.redactedCount, equals(0));
    final imported = importCsvToEntries(report.csv);
    expect(imported.entries.length, equals(1));

    final item = imported.entries.first;
    expect(item.id, equals('arc-20261224-rt01'));
    expect(item.dateWib, equals('2026-12-24'));
    expect(item.bow, equals(defaultBow));
    expect(item.drawLength, equals('28"'));
    expect(item.technique, equals('thumb-draw'));
    expect(item.distanceM, equals(18));
    expect(item.arrowCount, equals(12));
    expect(item.totalScore, equals(97));
    expect(item.notes, equals(session.notes));
  });

  test('bundled sample-archery-log.csv follows 10-column schema and has no sensitive patterns', () {
    final sample = File('assets/sample-archery-log.csv').readAsStringSync();
    final parsed = parseCsv(sample);
    expect(parsed.first, equals(csvColumns));

    final sanitized = sanitizeTrackerCsvWithReport(sample);
    expect(sanitized.redactedCount, equals(0));

    final imported = importCsvToEntries(sample);
    expect(imported.entries.length, equals(3));
    for (final entry in imported.entries) {
      expect(entry.bow, equals(defaultBow));
      expect(entry.drawLength, equals('28"'));
      expect(entry.technique, equals('thumb-draw'));
      expect(entry.arrowScores, isEmpty);
    }
  });

  test('ArcherySession JSON round-trip preserves arrowScores and supports legacy logs', () {
    const scores = <int>[10, 9, 8, 7, 10, 0];
    final session = ArcherySession(
      id: 'arc-20261229-json1',
      dateWib: '2026-12-29',
      bow: defaultBow,
      drawLength: '28"',
      technique: 'thumb-draw',
      distanceM: 18,
      arrowCount: scores.length,
      totalScore: 44,
      arrowScores: scores,
      notes: 'Tes JSON per panah.',
      createdAt: '2026-12-29T08:00:00+07:00',
    );

    final encoded = session.toJson();
    expect(encoded['arrowScores'], equals(scores));
    final decoded = ArcherySession.fromJson(encoded);
    expect(decoded.arrowScores, equals(scores));
    expect(decoded.arrowCount, equals(6));
    expect(decoded.totalScore, equals(44));

    final legacyJson = <String, dynamic>{
      'id': 'arc-20261220-legacy',
      'dateWib': '2026-12-20',
      'bow': defaultBow,
      'drawLength': '28"',
      'technique': 'thumb-draw',
      'distanceM': 10,
      'arrowCount': 12,
      'totalScore': 96,
      'notes': 'Legacy tanpa arrowScores',
      'createdAt': '2026-12-20T08:00:00+07:00',
    };
    final legacySession = ArcherySession.fromJson(legacyJson);
    expect(legacySession.arrowScores, isEmpty);
    expect(legacySession.arrowCount, equals(12));
    expect(legacySession.totalScore, equals(96));
    expect(legacySession.toJson().containsKey('arrowScores'), isFalse);
  });

  test('CSV export/import round-trip preserves arrow_1..arrow_n for 6 and 18 arrows', () {
    const scores6 = <int>[10, 9, 8, 7, 6, 8];
    final scores18 = List<int>.generate(18, (i) => (i * 3) % 11);
    final sum18 = scores18.fold<int>(0, (s, v) => s + v).toDouble();

    final report = exportEntriesToSanitizedCsv(<ArcherySession>[
      ArcherySession(
        id: 'arc-20261229-a6',
        dateWib: '2026-12-29',
        bow: defaultBow,
        drawLength: '28"',
        technique: 'thumb-draw',
        distanceM: 18,
        arrowCount: 6,
        totalScore: 48,
        arrowScores: scores6,
        createdAt: '2026-12-29T07:00:00+07:00',
      ),
      ArcherySession(
        id: 'arc-20261229-a18',
        dateWib: '2026-12-29',
        bow: defaultBow,
        drawLength: '28"',
        technique: 'thumb-draw',
        distanceM: 25,
        arrowCount: 18,
        totalScore: sum18,
        arrowScores: scores18,
        createdAt: '2026-12-29T09:00:00+07:00',
      ),
    ]);

    expect(report.redactedCount, equals(0));
    expect(report.csv, contains('arrow_1,10,pts'));
    expect(report.csv, contains('arrow_18,${scores18.last},pts'));

    final imported = importCsvToEntries(report.csv);
    expect(imported.entries.length, equals(2));

    final s6 = imported.entries.firstWhere((e) => e.id == 'arc-20261229-a6');
    expect(s6.arrowScores, equals(scores6));
    expect(s6.arrowCount, equals(6));
    expect(s6.totalScore, equals(48));

    final s18 = imported.entries.firstWhere((e) => e.id == 'arc-20261229-a18');
    expect(s18.arrowScores, equals(scores18));
    expect(s18.arrowCount, equals(18));
    expect(s18.totalScore, equals(sum18));
  });
}
