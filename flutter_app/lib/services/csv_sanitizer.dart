import '../models/archery_session.dart';

/// Skema 10 kolom CSV wajib (kompatibel 100% dengan versi web & backend Node.js).
const List<String> csvColumns = <String>[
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
];

final RegExp _alreadyRedactedRe = RegExp(r'^\[REDACTED_[A-Z0-9_]+\]$');
final RegExp _privateKeyRe = RegExp(
  r'-----BEGIN [A-Z0-9 ]*PRIVATE KEY-----[\s\S]*?(?:-----END [A-Z0-9 ]*PRIVATE KEY-----|$)',
  caseSensitive: false,
);
final RegExp _urlCredsRe = RegExp(
  r'\b([a-z][a-z0-9+.-]*://)([^/\s:@]+:[^/\s@]+)@',
  caseSensitive: false,
);
final RegExp _authHeaderRe = RegExp(
  r'\b(Bearer|Basic)\s+(?!\[REDACTED_)[A-Za-z0-9._~+/=-]{8,}',
  caseSensitive: false,
);
final RegExp _kvSecretRe = RegExp(
  r'''(["']?)\b(gemini_api_key|x[-_]?api[-_]?key|api[-_]?key|apikey|client[-_]?secret|api[-_]?secret|signing[-_]?secret|private[-_]?key|access[-_]?token|refresh[-_]?token|auth[-_]?token|id[-_]?token|token|password|passwd|passphrase|pwd|secret)\b\1(\s*[:=]\s*)(?:"([^"\r\n]*)"|'([^'\r\n]*)'|([^\s,;\r\n"'}]+))''',
  caseSensitive: false,
);
final List<RegExp> _tokenPatterns = <RegExp>[
  RegExp(r'\bAIza[0-9A-Za-z_-]{20,}\b'),
  RegExp(r'\bsk-[A-Za-z0-9_-]{16,}\b'),
  RegExp(r'\b(?:ghp|gho|ghu|ghs|ghr)_[A-Za-z0-9]{20,}\b'),
  RegExp(r'\bgithub_pat_[A-Za-z0-9_]{22,}\b'),
  RegExp(r'\bxox[baprs]-[A-Za-z0-9-]{16,}\b'),
  RegExp(r'\beyJ[A-Za-z0-9_-]{8,}\.eyJ[A-Za-z0-9_-]{8,}\.[A-Za-z0-9_-]{8,}\b'),
  RegExp(r'\b(?:tok|pat)_[A-Za-z0-9_-]{12,}\b'),
];
final RegExp _bracketedIpv6Re = RegExp(r'\[([0-9a-fA-F:]{2,39})\](?::(\d{1,5}))?');
final RegExp _ipv4Re = RegExp(
  r'(?<![\d.])((?:25[0-5]|2[0-4]\d|1\d\d|[1-9]?\d)(?:\.(?:25[0-5]|2[0-4]\d|1\d\d|[1-9]?\d)){3})(?::(\d{1,5}))?(?![\d.])',
);
final RegExp _hostPortRe = RegExp(
  r'\b((?:[a-zA-Z0-9-]+\.)+[a-zA-Z]{2,}|localhost):(\d{1,5})\b',
);
final RegExp _standaloneIpv6Re = RegExp(
  r'(?<![A-Za-z0-9:])(?:(?:[0-9a-fA-F]{1,4}:){7}[0-9a-fA-F]{1,4}|(?:[0-9a-fA-F]{1,4}:){1,7}:|(?:[0-9a-fA-F]{1,4}:){1,6}:[0-9a-fA-F]{1,4}|::(?:[0-9a-fA-F]{1,4}:){0,5}[0-9a-fA-F]{1,4}|fe80:(?::[0-9a-fA-F]{0,4}){1,4})(?![A-Za-z0-9:])',
);
final RegExp _emailRe = RegExp(
  r'(?<![A-Za-z0-9._%+\-/\]])[A-Za-z0-9](?:[A-Za-z0-9._%+-]{0,62}[A-Za-z0-9])?@(?:[A-Za-z0-9-]+\.)+[A-Za-z]{2,}\b',
);
final RegExp _validNegativeNumberRe = RegExp(r'^-\d+(?:[.,]\d+)?$');
final RegExp _negativeFormulaRe = RegExp(r'^-[A-Za-z(]');
final RegExp _dateWibRe = RegExp(r'^\d{4}-\d{2}-\d{2}$');

class SanitizeResult {
  const SanitizeResult({
    required this.value,
    required this.redactedCount,
    required this.categories,
  });

  final String value;
  final int redactedCount;
  final List<String> categories;
}

class CsvSanitizeReport {
  const CsvSanitizeReport({
    required this.csv,
    required this.redactedCount,
    required this.categories,
    required this.rowCount,
  });

  final String csv;
  final int redactedCount;
  final List<String> categories;
  final int rowCount;
}

class CsvImportResult {
  const CsvImportResult({
    required this.entries,
    required this.redactedCount,
  });

  final List<ArcherySession> entries;
  final int redactedCount;
}

/// Menyamarkan pola sensitif (IP/port, host:port, token, password, secret, api_key, private key).
/// Bersifat idempoten: teks yang sudah disamarkan tidak akan dimutasi ulang.
SanitizeResult sanitizeText(String? input) {
  final source = input ?? '';
  if (source.isEmpty) {
    return const SanitizeResult(value: '', redactedCount: 0, categories: []);
  }

  var value = source;
  var redactedCount = 0;
  final categorySet = <String>{};

  String mark(String category, String replacement) {
    redactedCount += 1;
    categorySet.add(category);
    return replacement;
  }

  // 1. Private key PEM block
  value = value.replaceAllMapped(
    _privateKeyRe,
    (_) => mark('private_key', '[REDACTED_PRIVATE_KEY]'),
  );

  // 2. Kredensial tertanam di URL (scheme://user:pass@host)
  value = value.replaceAllMapped(
    _urlCredsRe,
    (m) => '${m.group(1)}${mark('credential', '[REDACTED_CREDENTIAL]')}@',
  );

  // 3. Header Authorization (Bearer / Basic)
  value = value.replaceAllMapped(
    _authHeaderRe,
    (m) => '${m.group(1)} ${mark('token', '[REDACTED_TOKEN]')}',
  );

  // 4. Key-value kredensial (api_key, token, password, secret, dll.)
  value = value.replaceAllMapped(_kvSecretRe, (m) {
    final keyQuote = m.group(1) ?? '';
    final keyName = m.group(2) ?? '';
    final sep = m.group(3) ?? '=';
    final dqVal = m.group(4);
    final sqVal = m.group(5);
    final bareVal = m.group(6);
    final candidate = dqVal ?? sqVal ?? bareVal ?? '';

    if (candidate.isEmpty || _alreadyRedactedRe.hasMatch(candidate.trim())) {
      return m.group(0)!;
    }

    final lowerKey = keyName.toLowerCase();
    var label = '[REDACTED_SECRET]';
    var category = 'secret';

    if (lowerKey.contains('key')) {
      label = '[REDACTED_API_KEY]';
      category = 'api_key';
    } else if (lowerKey.contains('pass') || lowerKey == 'pwd') {
      label = '[REDACTED_PASSWORD]';
      category = 'password';
    } else if (lowerKey.contains('token')) {
      label = '[REDACTED_TOKEN]';
      category = 'token';
    }

    final replacement = mark(category, label);
    if (dqVal != null) {
      return '$keyQuote$keyName$keyQuote$sep"$replacement"';
    }
    if (sqVal != null) {
      return "$keyQuote$keyName$keyQuote$sep'$replacement'";
    }
    return '$keyQuote$keyName$keyQuote$sep$replacement';
  });

  // 5. Pola token/API key terkenal yang berdiri sendiri
  for (final pattern in _tokenPatterns) {
    value = value.replaceAllMapped(pattern, (m) {
      final token = m.group(0)!;
      if (_alreadyRedactedRe.hasMatch(token)) {
        return token;
      }
      return mark('token', '[REDACTED_TOKEN]');
    });
  }

  // 6. Bracketed IPv6 dengan port opsional
  value = value.replaceAllMapped(_bracketedIpv6Re, (m) {
    final addr = m.group(1) ?? '';
    final port = m.group(2);
    if (!addr.contains(':')) {
      return m.group(0)!;
    }
    if (port != null) {
      final portNum = int.tryParse(port);
      if (portNum != null && portNum >= 1 && portNum <= 65535) {
        return mark('ip_port', '[REDACTED_IP_PORT]');
      }
    }
    return mark('ip', '[REDACTED_IP]');
  });

  // 7. IPv4 valid (0-255 per oktet) dengan port opsional
  value = value.replaceAllMapped(_ipv4Re, (m) {
    final port = m.group(2);
    if (port != null) {
      final portNum = int.tryParse(port);
      if (portNum != null && portNum >= 1 && portNum <= 65535) {
        return mark('ip_port', '[REDACTED_IP_PORT]');
      }
    }
    return mark('ip', '[REDACTED_IP]');
  });

  // 8. Hostname dengan port (menghindari false positive jam seperti 14:30)
  value = value.replaceAllMapped(_hostPortRe, (m) {
    final host = m.group(1) ?? '';
    final portNum = int.tryParse(m.group(2) ?? '');
    if (portNum == null || portNum < 1 || portNum > 65535 || host.contains('[')) {
      return m.group(0)!;
    }
    return mark('host_port', '[REDACTED_HOST_PORT]');
  });

  // 9. Standalone IPv6
  value = value.replaceAllMapped(_standaloneIpv6Re, (m) {
    final hit = m.group(0)!;
    if (hit == '::') {
      return hit;
    }
    return mark('ip', '[REDACTED_IP]');
  });

  // 10. Alamat email PII (setelah kredensial URL agar user:pass@host tidak tertimpa)
  value = value.replaceAllMapped(_emailRe, (m) {
    final hit = m.group(0)!;
    if (_alreadyRedactedRe.hasMatch(hit)) {
      return hit;
    }
    return mark('email', '[REDACTED_EMAIL]');
  });

  return SanitizeResult(
    value: value,
    redactedCount: redactedCount,
    categories: categorySet.toList(),
  );
}

String neutralizeFormulaCell(String raw) {
  if (raw.isEmpty) {
    return '';
  }
  final first = raw[0];
  if (first == '=' || first == '+' || first == '@') {
    return "'$raw";
  }
  if (first == '-' &&
      !_validNegativeNumberRe.hasMatch(raw.trim()) &&
      _negativeFormulaRe.hasMatch(raw)) {
    return "'$raw";
  }
  return raw;
}

String escapeCsvCell(String raw) {
  if (raw.contains('"') ||
      raw.contains(',') ||
      raw.contains('\n') ||
      raw.contains('\r')) {
    return '"${raw.replaceAll('"', '""')}"';
  }
  return raw;
}

/// Parser CSV RFC 4180 (mendukung BOM, CRLF/LF, kutip ganda, dan multi-baris dalam sel).
List<List<String>> parseCsv(String csvString) {
  final text = csvString.startsWith('\uFEFF') ? csvString.substring(1) : csvString;
  final rows = <List<String>>[];
  var row = <String>[];
  final cell = StringBuffer();
  var inQuotes = false;

  for (var i = 0; i < text.length; i += 1) {
    final ch = text[i];

    if (inQuotes) {
      if (ch == '"') {
        if (i + 1 < text.length && text[i + 1] == '"') {
          cell.write('"');
          i += 1;
        } else {
          inQuotes = false;
        }
      } else {
        cell.write(ch);
      }
      continue;
    }

    if (ch == '"') {
      inQuotes = true;
    } else if (ch == ',') {
      row.add(cell.toString());
      cell.clear();
    } else if (ch == '\r') {
      if (i + 1 < text.length && text[i + 1] == '\n') {
        i += 1;
      }
      row.add(cell.toString());
      cell.clear();
      rows.add(row);
      row = <String>[];
    } else if (ch == '\n') {
      row.add(cell.toString());
      cell.clear();
      rows.add(row);
      row = <String>[];
    } else {
      cell.write(ch);
    }
  }

  if (cell.isNotEmpty || row.isNotEmpty) {
    row.add(cell.toString());
    rows.add(row);
  }

  return rows
      .where((r) => !(r.length == 1 && r.first.trim().isEmpty))
      .toList();
}

String serializeCsv(
  List<Map<String, String>> rows, {
  List<String> columns = csvColumns,
}) {
  final lines = <String>[columns.map(escapeCsvCell).join(',')];
  for (final rowObj in rows) {
    lines.add(columns.map((col) => escapeCsvCell(rowObj[col] ?? '')).join(','));
  }
  return lines.join('\n');
}

CsvSanitizeReport sanitizeTrackerCsvWithReport(String csvString) {
  if (csvString.trim().isEmpty) {
    return const CsvSanitizeReport(
      csv: '',
      redactedCount: 0,
      categories: [],
      rowCount: 0,
    );
  }

  final parsed = parseCsv(csvString);
  if (parsed.isEmpty) {
    return const CsvSanitizeReport(
      csv: '',
      redactedCount: 0,
      categories: [],
      rowCount: 0,
    );
  }

  final header = parsed.first.map((col) => col.trim()).toList();
  final sanitizedFlagIdx = header.indexOf('sanitized_flag');
  final categorySet = <String>{};
  var redactedCount = 0;

  if (!header.contains('entry_id') && parsed.length == 1 && header.length == 1) {
    final result = sanitizeText(csvString);
    return CsvSanitizeReport(
      csv: result.value,
      redactedCount: result.redactedCount,
      categories: result.categories,
      rowCount: 1,
    );
  }

  final lines = <String>[header.map(escapeCsvCell).join(',')];
  for (var i = 1; i < parsed.length; i += 1) {
    final row = parsed[i];
    final cleanRow = List<String>.generate(header.length, (colIdx) {
      if (colIdx == sanitizedFlagIdx) {
        return 'true';
      }
      final rawCell = colIdx < row.length ? row[colIdx] : '';
      final result = sanitizeText(rawCell);
      redactedCount += result.redactedCount;
      categorySet.addAll(result.categories);
      return escapeCsvCell(neutralizeFormulaCell(result.value));
    });
    lines.add(cleanRow.join(','));
  }

  return CsvSanitizeReport(
    csv: lines.join('\n'),
    redactedCount: redactedCount,
    categories: categorySet.toList(),
    rowCount: parsed.length > 1 ? parsed.length - 1 : 0,
  );
}

/// Fungsi utama sanitasi CSV tracker sebelum diekspor atau dikirim ke backend AI.
String sanitizeTrackerCsv(String csvString) {
  return sanitizeTrackerCsvWithReport(csvString).csv;
}

String _buildTitle(ArcherySession entry) {
  final bow = entry.bow.trim().isEmpty ? defaultBow : entry.bow.trim();
  final technique = entry.technique.trim().isEmpty
      ? defaultTechnique
      : entry.technique.trim();
  return '$bow | $technique';
}

({String bow, String technique}) _parseTitle(String title) {
  final text = title.trim();
  if (text.isEmpty) {
    return (bow: defaultBow, technique: defaultTechnique);
  }
  final parts = text.split('|').map((part) => part.trim()).toList();
  if (parts.length >= 2) {
    return (
      bow: parts.first.isEmpty ? defaultBow : parts.first,
      technique: parts.sublist(1).join(' | ').trim().isEmpty
          ? defaultTechnique
          : parts.sublist(1).join(' | ').trim(),
    );
  }
  return (bow: text, technique: defaultTechnique);
}

List<Map<String, String>> entriesToCsvRows(List<ArcherySession> entries) {
  final rows = <Map<String, String>>[];

  for (final entry in entries) {
    final title = _buildTitle(entry);
    final notesClean = sanitizeText(entry.notes).value;
    final drawInches = parseDrawLengthInches(entry.drawLength);

    rows.add(<String, String>{
      'entry_id': entry.id,
      'date_wib': entry.dateWib,
      'module': defaultModule,
      'title': title,
      'metric_name': 'total_score',
      'metric_value': formatNumberValue(entry.totalScore),
      'unit': 'pts',
      'status': entry.status,
      'sanitized_flag': 'true',
      'notes': notesClean,
    });

    rows.add(<String, String>{
      'entry_id': entry.id,
      'date_wib': entry.dateWib,
      'module': defaultModule,
      'title': title,
      'metric_name': 'arrow_count',
      'metric_value': entry.arrowCount.toString(),
      'unit': 'arrows',
      'status': entry.status,
      'sanitized_flag': 'true',
      'notes': '',
    });

    rows.add(<String, String>{
      'entry_id': entry.id,
      'date_wib': entry.dateWib,
      'module': defaultModule,
      'title': title,
      'metric_name': 'distance',
      'metric_value': formatNumberValue(entry.distanceM),
      'unit': 'm',
      'status': entry.status,
      'sanitized_flag': 'true',
      'notes': '',
    });

    rows.add(<String, String>{
      'entry_id': entry.id,
      'date_wib': entry.dateWib,
      'module': defaultModule,
      'title': title,
      'metric_name': 'draw_length',
      'metric_value': formatNumberValue(drawInches),
      'unit': 'in',
      'status': entry.status,
      'sanitized_flag': 'true',
      'notes': '',
    });

    for (var idx = 0; idx < entry.arrowScores.length; idx += 1) {
      rows.add(<String, String>{
        'entry_id': entry.id,
        'date_wib': entry.dateWib,
        'module': defaultModule,
        'title': title,
        'metric_name': 'arrow_${idx + 1}',
        'metric_value': entry.arrowScores[idx].toString(),
        'unit': 'pts',
        'status': entry.status,
        'sanitized_flag': 'true',
        'notes': '',
      });
    }
  }

  return rows;
}

CsvSanitizeReport exportEntriesToSanitizedCsv(List<ArcherySession> entries) {
  final rawCsv = serializeCsv(entriesToCsvRows(entries), columns: csvColumns);
  return sanitizeTrackerCsvWithReport(rawCsv);
}

final RegExp _arrowMetricRe = RegExp(r'^(?:arrow_|a)(\d+)$');

CsvImportResult importCsvToEntries(String csvString) {
  final parsed = parseCsv(csvString);
  if (parsed.length < 2) {
    throw const FormatException('File CSV kosong atau tidak memiliki baris data.');
  }

  final header = parsed.first.map((col) => col.trim()).toList();
  final missing = csvColumns.where((col) => !header.contains(col)).toList();
  if (missing.isNotEmpty) {
    throw FormatException('Kolom CSV wajib tidak lengkap: ${missing.join(', ')}');
  }

  final colIdx = <String, int>{
    for (var i = 0; i < header.length; i += 1) header[i]: i,
  };

  String cellOf(List<String> row, String name) {
    final idx = colIdx[name]!;
    return idx < row.length ? row[idx].trim() : '';
  }

  final grouped = <String, ArcherySession>{};
  final arrowScoresByEntry = <String, Map<int, int>>{};
  var redactedCount = 0;

  for (var i = 1; i < parsed.length; i += 1) {
    final row = parsed[i];
    final entryId = cellOf(row, 'entry_id');
    if (entryId.isEmpty) {
      continue;
    }

    final rawDate = cellOf(row, 'date_wib');
    final dateWib = _dateWibRe.hasMatch(rawDate) ? rawDate : getTodayWib();
    final title = cellOf(row, 'title');
    final metricName = cellOf(row, 'metric_name').toLowerCase();
    final metricNum = double.tryParse(cellOf(row, 'metric_value'));
    final rawStatus = cellOf(row, 'status');
    final status = rawStatus.isEmpty ? 'logged' : rawStatus;
    final cleanNotes = sanitizeText(cellOf(row, 'notes'));
    redactedCount += cleanNotes.redactedCount;

    if (!grouped.containsKey(entryId)) {
      final parsedTitle = _parseTitle(title);
      final cleanBow = sanitizeText(parsedTitle.bow);
      final cleanTech = sanitizeText(parsedTitle.technique);
      redactedCount += cleanBow.redactedCount + cleanTech.redactedCount;

      grouped[entryId] = ArcherySession(
        id: entryId,
        dateWib: dateWib,
        bow: cleanBow.value,
        drawLength: defaultDrawLength,
        technique: cleanTech.value,
        distanceM: 18,
        arrowCount: 6,
        totalScore: 0,
        status: status,
        sanitizedFlag: true,
        notes: '',
        createdAt: '${dateWib}T08:00:00+07:00',
      );
    }

    var record = grouped[entryId]!;
    if (cleanNotes.value.isNotEmpty) {
      final merged = record.notes.isEmpty
          ? cleanNotes.value
          : '${record.notes} | ${cleanNotes.value}';
      record = record.copyWith(notes: merged);
    }

    if (metricNum != null && metricNum.isFinite) {
      if (metricName == 'total_score' || metricName == 'score') {
        record = record.copyWith(totalScore: metricNum < 0 ? 0 : metricNum);
      } else if (metricName == 'arrow_count' || metricName == 'arrows') {
        record = record.copyWith(arrowCount: metricNum < 1 ? 1 : metricNum.round());
      } else if (metricName == 'distance' || metricName == 'distance_m') {
        record = record.copyWith(distanceM: metricNum < 1 ? 1 : metricNum);
      } else if (metricName == 'draw_length' || metricName == 'draw_length_in') {
        record = record.copyWith(drawLength: formatDrawLength(metricNum));
      } else {
        final match = _arrowMetricRe.firstMatch(metricName);
        if (match != null) {
          final arrowIdx = int.tryParse(match.group(1)!);
          final intScore = metricNum.round();
          if (arrowIdx != null &&
              arrowIdx >= 1 &&
              arrowIdx <= maxArrowsPerSession &&
              metricNum == intScore.toDouble() &&
              intScore >= minArrowScore &&
              intScore <= maxArrowScore) {
            (arrowScoresByEntry[entryId] ??= <int, int>{})[arrowIdx] = intScore;
          }
        }
      }
    }

    grouped[entryId] = record;
  }

  for (final entryId in grouped.keys.toList()) {
    final scoreMap = arrowScoresByEntry[entryId];
    if (scoreMap != null && scoreMap.isNotEmpty) {
      final sortedKeys = scoreMap.keys.toList()..sort();
      final orderedScores = List<int>.unmodifiable(
        sortedKeys.map((k) => scoreMap[k]!),
      );
      final sum = orderedScores.fold<int>(0, (s, v) => s + v).toDouble();
      grouped[entryId] = grouped[entryId]!.copyWith(
        arrowCount: orderedScores.length,
        totalScore: sum,
        arrowScores: orderedScores,
      );
    }
  }

  return CsvImportResult(
    entries: grouped.values.toList(),
    redactedCount: redactedCount,
  );
}
