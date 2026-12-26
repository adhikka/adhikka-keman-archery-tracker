import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'csv_sanitizer.dart';

const int maxPayloadBytes = 256 * 1024;
const Duration defaultInsightTimeout = Duration(seconds: 15);

class TrackerInsightException implements Exception {
  const TrackerInsightException(
    this.message, {
    this.code = 'UNKNOWN',
    this.statusCode = 0,
    this.retryAfterSeconds,
  });

  final String message;
  final String code;
  final int statusCode;
  final int? retryAfterSeconds;

  @override
  String toString() => message;
}

class TrackerInsightResult {
  const TrackerInsightResult({
    required this.insight,
    required this.model,
    required this.redactedCount,
    required this.payloadBytes,
    required this.generatedAt,
  });

  final String insight;
  final String? model;
  final int redactedCount;
  final int payloadBytes;
  final String generatedAt;
}

class InsightHttpResponse {
  const InsightHttpResponse({
    required this.statusCode,
    required this.body,
    this.retryAfterHeader,
  });

  final int statusCode;
  final String body;
  final String? retryAfterHeader;
}

typedef InsightTransport = Future<InsightHttpResponse> Function({
  required Uri uri,
  required String body,
  required Duration timeout,
  required void Function(void Function() cancelFn) registerCancel,
});

int? _parseRetryAfter(String? value) {
  if (value == null || value.trim().isEmpty) {
    return null;
  }
  final asSeconds = int.tryParse(value.trim());
  if (asSeconds != null && asSeconds >= 0) {
    return asSeconds;
  }
  final asDate = HttpDate.parse(value.trim());
  final diff = asDate.difference(DateTime.now().toUtc()).inSeconds;
  return diff > 0 ? diff : 0;
}

Uri validateAndBuildInsightUri(String rawBaseOrEndpoint) {
  final trimmed = rawBaseOrEndpoint.trim();
  if (trimmed.isEmpty) {
    throw const TrackerInsightException(
      'URL backend AI belum diatur. Isi URL server HTTPS yang menjalankan POST /api/tracker-insight.',
      code: 'BAD_CONFIG',
    );
  }

  final parsed = Uri.tryParse(trimmed);
  if (parsed == null || !parsed.hasScheme || parsed.host.isEmpty) {
    throw const TrackerInsightException(
      'Format URL backend AI tidak valid. Contoh: https://api.domain-anda.id',
      code: 'BAD_CONFIG',
    );
  }

  final isLocalHost = parsed.host == '127.0.0.1' ||
      parsed.host == 'localhost' ||
      parsed.host == '10.0.2.2';
  if (parsed.scheme != 'https' && !(parsed.scheme == 'http' && isLocalHost)) {
    throw const TrackerInsightException(
      'Demi keamanan, endpoint AI wajib menggunakan HTTPS (HTTP hanya diizinkan untuk localhost/emulator).',
      code: 'INSECURE_URL',
    );
  }

  if (parsed.path.endsWith('/api/tracker-insight')) {
    return parsed;
  }
  final normalizedBase = trimmed.endsWith('/')
      ? trimmed.substring(0, trimmed.length - 1)
      : trimmed;
  return Uri.parse('$normalizedBase/api/tracker-insight');
}

/// Klien AI Insight aman berbasis `dart:io` HttpClient (tanpa API key di dalam APK).
class AiInsightClient {
  AiInsightClient({InsightTransport? transport})
      : _transport = transport ?? _defaultHttpTransport;

  final InsightTransport _transport;
  bool _inFlight = false;
  bool _cancelledByUser = false;
  void Function()? _activeCancel;

  bool get isInFlight => _inFlight;

  void cancelActiveRequest() {
    if (_inFlight) {
      _cancelledByUser = true;
      _activeCancel?.call();
    }
  }

  static Future<InsightHttpResponse> _defaultHttpTransport({
    required Uri uri,
    required String body,
    required Duration timeout,
    required void Function(void Function() cancelFn) registerCancel,
  }) async {
    final client = HttpClient()..connectionTimeout = timeout;
    registerCancel(() => client.close(force: true));

    try {
      final req = await client.postUrl(uri).timeout(timeout);
      req.headers.set(HttpHeaders.contentTypeHeader, 'application/json; charset=utf-8');
      req.headers.set(HttpHeaders.acceptHeader, 'application/json');
      final payloadBytes = utf8.encode(body);
      req.contentLength = payloadBytes.length;
      req.add(payloadBytes);

      final res = await req.close().timeout(timeout);
      final responseBody = await utf8.decodeStream(res).timeout(timeout);
      return InsightHttpResponse(
        statusCode: res.statusCode,
        body: responseBody,
        retryAfterHeader: res.headers.value('retry-after'),
      );
    } finally {
      client.close();
    }
  }

  Future<TrackerInsightResult> requestTrackerInsight({
    required String endpointUrl,
    required String csv,
    String focus = '',
    String dateFilter = 'all',
    Duration timeout = defaultInsightTimeout,
  }) async {
    if (_inFlight) {
      throw const TrackerInsightException(
        'Permintaan analisis AI masih berlangsung. Tunggu hingga selesai sebelum mengirim ulang.',
        code: 'IN_FLIGHT',
      );
    }

    if (csv.trim().isEmpty) {
      throw const TrackerInsightException(
        'Data CSV masih kosong. Catat minimal satu sesi latihan terlebih dahulu.',
        code: 'BAD_REQUEST',
        statusCode: 400,
      );
    }

    final uri = validateAndBuildInsightUri(endpointUrl);

    // Defense-in-depth: sanitasi ulang CSV sebelum keluar dari perangkat
    final sanitized = sanitizeTrackerCsvWithReport(csv);
    final bodyObj = <String, dynamic>{
      'csv': sanitized.csv,
      'focus': focus.trim().length > 200 ? focus.trim().substring(0, 200) : focus.trim(),
      'dateFilter': dateFilter.trim().isEmpty ? 'all' : dateFilter.trim(),
      'clientMeta': <String, dynamic>{
        'sanitized': true,
        'redactedCount': sanitized.redactedCount,
        'rowCount': sanitized.rowCount,
      },
    };

    final bodyText = jsonEncode(bodyObj);
    final byteLength = utf8.encode(bodyText).length;
    if (byteLength > maxPayloadBytes) {
      final kb = (byteLength / 1024).ceil();
      throw TrackerInsightException(
        'Ukuran payload melebihi batas maksimal 256 KB ($kb KB). Filter rentang tanggal yang lebih kecil.',
        code: 'PAYLOAD_TOO_LARGE',
        statusCode: 413,
      );
    }

    _inFlight = true;
    _cancelledByUser = false;

    try {
      final response = await _transport(
        uri: uri,
        body: bodyText,
        timeout: timeout,
        registerCancel: (cancelFn) {
          _activeCancel = cancelFn;
        },
      );

      Map<String, dynamic>? decoded;
      if (response.body.trim().isNotEmpty) {
        try {
          final jsonVal = jsonDecode(response.body);
          if (jsonVal is Map<String, dynamic>) {
            decoded = jsonVal;
          }
        } catch (_) {
          decoded = null;
        }
      }

      if (response.statusCode < 200 || response.statusCode >= 300) {
        final serverError = decoded?['error'] as String?;
        if (response.statusCode == 429) {
          int? retryAfter;
          try {
            retryAfter = _parseRetryAfter(response.retryAfterHeader);
          } catch (_) {
            retryAfter = null;
          }
          final waitHint = retryAfter != null
              ? ' Coba lagi dalam $retryAfter detik.'
              : ' Coba lagi beberapa saat lagi.';
          throw TrackerInsightException(
            '${serverError ?? 'Terlalu banyak permintaan ke layanan AI (429).'}$waitHint',
            code: 'RATE_LIMITED',
            statusCode: 429,
            retryAfterSeconds: retryAfter,
          );
        }

        if (response.statusCode == 413) {
          throw TrackerInsightException(
            serverError ?? 'Payload ditolak server karena melebihi batas maksimal 256 KB.',
            code: 'PAYLOAD_TOO_LARGE',
            statusCode: 413,
          );
        }

        if (response.statusCode >= 500) {
          throw TrackerInsightException(
            serverError ?? 'Layanan AI sedang bermasalah (HTTP ${response.statusCode}).',
            code: 'SERVER_ERROR',
            statusCode: response.statusCode,
          );
        }

        throw TrackerInsightException(
          serverError ?? 'Permintaan gagal diproses (HTTP ${response.statusCode}).',
          code: 'BAD_REQUEST',
          statusCode: response.statusCode,
        );
      }

      final serverRedacted = decoded?['redactedCount'];
      final totalRedacted = serverRedacted is num && serverRedacted > sanitized.redactedCount
          ? serverRedacted.round()
          : sanitized.redactedCount;

      return TrackerInsightResult(
        insight: '${decoded?['insight'] ?? ''}',
        model: decoded?['model'] as String?,
        redactedCount: totalRedacted,
        payloadBytes: byteLength,
        generatedAt: '${decoded?['generatedAt'] ?? DateTime.now().toUtc().toIso8601String()}',
      );
    } on TrackerInsightException {
      rethrow;
    } on TimeoutException {
      throw TrackerInsightException(
        'Permintaan analisis melebihi batas waktu (${timeout.inSeconds} detik).',
        code: 'TIMEOUT',
      );
    } on SocketException {
      if (_cancelledByUser) {
        throw const TrackerInsightException(
          'Permintaan analisis dibatalkan.',
          code: 'CANCELLED',
        );
      }
      throw const TrackerInsightException(
        'Gagal terhubung ke server AI (kesalahan jaringan). Pastikan URL backend aktif.',
        code: 'NETWORK_ERROR',
      );
    } catch (_) {
      if (_cancelledByUser) {
        throw const TrackerInsightException(
          'Permintaan analisis dibatalkan.',
          code: 'CANCELLED',
        );
      }
      throw const TrackerInsightException(
        'Gagal terhubung ke server AI (kesalahan jaringan).',
        code: 'NETWORK_ERROR',
      );
    } finally {
      _inFlight = false;
      _activeCancel = null;
      _cancelledByUser = false;
    }
  }
}
