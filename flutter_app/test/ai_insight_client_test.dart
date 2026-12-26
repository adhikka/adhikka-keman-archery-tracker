import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:tracker/services/ai_insight_client.dart';
import 'package:tracker/services/csv_sanitizer.dart';

void main() {
  final sampleCsv =
      '${csvColumns.join(',')}\narc-1,2026-12-24,traditional_archery,bow | thumb-draw,total_score,100,pts,logged,false,"api_key=AIzaSyDummySecretValue123456789 host 192.168.1.9:8080"';

  test('validateAndBuildInsightUri enforces HTTPS for remote hosts and allows localhost', () {
    expect(
      () => validateAndBuildInsightUri('http://api.example.invalid'),
      throwsA(
        isA<TrackerInsightException>().having((e) => e.code, 'code', 'INSECURE_URL'),
      ),
    );
    expect(
      validateAndBuildInsightUri('https://api.example.invalid').toString(),
      equals('https://api.example.invalid/api/tracker-insight'),
    );
    expect(
      validateAndBuildInsightUri('http://127.0.0.1:3000').toString(),
      equals('http://127.0.0.1:3000/api/tracker-insight'),
    );
  });

  test('requestTrackerInsight sanitizes CSV before sending', () async {
    String? sentBody;
    Uri? sentUri;

    final client = AiInsightClient(
      transport: ({required uri, required body, required timeout, required registerCancel}) async {
        sentUri = uri;
        sentBody = body;
        return InsightHttpResponse(
          statusCode: 200,
          body: jsonEncode(<String, dynamic>{
            'insight': 'Tren skor meningkat stabil.',
            'model': 'gemini-2.5-flash',
            'redactedCount': 2,
          }),
        );
      },
    );

    final result = await client.requestTrackerInsight(
      endpointUrl: 'https://api.example.invalid',
      csv: sampleCsv,
      focus: 'rilis',
    );

    expect(sentUri?.path, equals('/api/tracker-insight'));
    expect(sentBody, isNot(contains('AIzaSyDummySecretValue')));
    expect(sentBody, isNot(contains('192.168.1.9:8080')));
    expect(result.insight, equals('Tren skor meningkat stabil.'));
  });

  test('requestTrackerInsight prevents double-submit', () async {
    final completer = Completer<InsightHttpResponse>();
    final client = AiInsightClient(
      transport: ({required uri, required body, required timeout, required registerCancel}) {
        return completer.future;
      },
    );

    final first = client.requestTrackerInsight(
      endpointUrl: 'https://api.example.invalid',
      csv: sampleCsv,
    );
    expect(client.isInFlight, isTrue);

    await expectLater(
      client.requestTrackerInsight(
        endpointUrl: 'https://api.example.invalid',
        csv: sampleCsv,
      ),
      throwsA(
        isA<TrackerInsightException>().having((e) => e.code, 'code', 'IN_FLIGHT'),
      ),
    );

    completer.complete(
      InsightHttpResponse(
        statusCode: 200,
        body: jsonEncode(<String, dynamic>{'insight': 'Selesai'}),
      ),
    );
    final res = await first;
    expect(res.insight, equals('Selesai'));
    expect(client.isInFlight, isFalse);
  });

  test('requestTrackerInsight handles 429, 503, timeout, and >256 KB payloads', () async {
    final client429 = AiInsightClient(
      transport: ({required uri, required body, required timeout, required registerCancel}) async {
        return InsightHttpResponse(
          statusCode: 429,
          body: jsonEncode(<String, dynamic>{'error': 'Kuota habis.'}),
          retryAfterHeader: '15',
        );
      },
    );
    await expectLater(
      client429.requestTrackerInsight(endpointUrl: 'https://api.example.invalid', csv: sampleCsv),
      throwsA(
        isA<TrackerInsightException>()
            .having((e) => e.code, 'code', 'RATE_LIMITED')
            .having((e) => e.retryAfterSeconds, 'retryAfter', 15),
      ),
    );

    final client503 = AiInsightClient(
      transport: ({required uri, required body, required timeout, required registerCancel}) async {
        return InsightHttpResponse(
          statusCode: 503,
          body: jsonEncode(<String, dynamic>{'error': 'Server AI belum aktif.'}),
        );
      },
    );
    await expectLater(
      client503.requestTrackerInsight(endpointUrl: 'https://api.example.invalid', csv: sampleCsv),
      throwsA(
        isA<TrackerInsightException>()
            .having((e) => e.code, 'code', 'SERVER_ERROR')
            .having((e) => e.statusCode, 'statusCode', 503),
      ),
    );

    final clientTimeout = AiInsightClient(
      transport: ({required uri, required body, required timeout, required registerCancel}) async {
        throw TimeoutException('timeout');
      },
    );
    await expectLater(
      clientTimeout.requestTrackerInsight(
        endpointUrl: 'https://api.example.invalid',
        csv: sampleCsv,
      ),
      throwsA(
        isA<TrackerInsightException>().having((e) => e.code, 'code', 'TIMEOUT'),
      ),
    );

    final oversized = '${csvColumns.join(',')}\narc-b,2026-12-24,traditional_archery,bow,total_score,10,pts,logged,true,${'x' * (maxPayloadBytes + 500)}';
    await expectLater(
      client503.requestTrackerInsight(
        endpointUrl: 'https://api.example.invalid',
        csv: oversized,
      ),
      throwsA(
        isA<TrackerInsightException>().having((e) => e.code, 'code', 'PAYLOAD_TOO_LARGE'),
      ),
    );
  });
}
