import 'archery_session.dart';

const List<String> _weekdaysId = <String>[
  'Sen',
  'Sel',
  'Rab',
  'Kam',
  'Jum',
  'Sab',
  'Min',
];

const List<String> _monthsId = <String>[
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'Mei',
  'Jun',
  'Jul',
  'Agu',
  'Sep',
  'Okt',
  'Nov',
  'Des',
];

DateTime? _parseIsoDateUtc(String dateWib) {
  final parts = dateWib.trim().split('-');
  if (parts.length != 3) {
    return null;
  }
  final y = int.tryParse(parts[0]);
  final m = int.tryParse(parts[1]);
  final d = int.tryParse(parts[2]);
  if (y == null || m == null || d == null || m < 1 || m > 12 || d < 1 || d > 31) {
    return null;
  }
  final date = DateTime.utc(y, m, d);
  if (date.year != y || date.month != m || date.day != d) {
    return null;
  }
  return date;
}

/// Format tanggal ISO YYYY-MM-DD ke format ringkas Indonesia (mis. "Kam, 31 Des 2026").
String formatIndonesianDateWib(String dateWib) {
  final parsed = _parseIsoDateUtc(dateWib);
  if (parsed == null) {
    return dateWib;
  }
  final weekday = _weekdaysId[parsed.weekday - 1];
  final month = _monthsId[parsed.month - 1];
  return '$weekday, ${parsed.day} $month ${parsed.year}';
}

/// Ekstrak angka hari dan singkatan bulan Indonesia untuk lingkaran timeline kiri.
({String day, String month}) extractTimelineRailParts(String dateWib) {
  final parsed = _parseIsoDateUtc(dateWib);
  if (parsed == null) {
    final trimmed = dateWib.trim();
    return (
      day: trimmed.length >= 2 ? trimmed.substring(trimmed.length - 2) : trimmed,
      month: '',
    );
  }
  return (
    day: parsed.day.toString(),
    month: _monthsId[parsed.month - 1],
  );
}

/// Ekstrak jam WIB (HH:mm) dari ISO timestamp bila tersedia; null jika hanya tanggal/tidak valid.
String? formatSessionClockWib(String createdAt) {
  final raw = createdAt.trim();
  if (!raw.contains('T')) {
    return null;
  }
  final parsed = DateTime.tryParse(raw);
  if (parsed == null) {
    return null;
  }
  final wib = parsed.toUtc().add(const Duration(hours: 7));
  final hh = wib.hour.toString().padLeft(2, '0');
  final mm = wib.minute.toString().padLeft(2, '0');
  return '$hh:$mm';
}

class NumberedDailySession {
  const NumberedDailySession({
    required this.session,
    required this.sequenceNumber,
    required this.wibClock,
    required this.overridePills,
  });

  final ArcherySession session;
  final int sequenceNumber;
  final String? wibClock;
  final List<String> overridePills;
}

class DailyHistoryGroup {
  const DailyHistoryGroup({
    required this.dateWib,
    required this.formattedDate,
    required this.railDay,
    required this.railMonth,
    required this.sessions,
    required this.sessionCount,
    required this.totalArrows,
    required this.totalScore,
    required this.averagePerSession,
    required this.averagePerArrow,
    required this.primaryBow,
    required this.bowSummary,
    required this.primaryDrawLength,
    required this.drawLengthSummary,
    required this.primaryTechnique,
    required this.techniqueSummary,
    required this.primaryDistanceLabel,
    required this.distanceSummary,
  });

  final String dateWib;
  final String formattedDate;
  final String railDay;
  final String railMonth;

  /// Urutan terbaru di atas (Sesi #N -> ... -> Sesi #1).
  final List<NumberedDailySession> sessions;
  final int sessionCount;
  final int totalArrows;
  final double totalScore;
  final double averagePerSession;
  final double averagePerArrow;

  final String primaryBow;
  final String bowSummary;
  final String primaryDrawLength;
  final String drawLengthSummary;
  final String primaryTechnique;
  final String techniqueSummary;
  final String primaryDistanceLabel;
  final String distanceSummary;
}

String _pickPrimary(List<String> newestFirstValues) {
  final counts = <String, int>{};
  for (final value in newestFirstValues) {
    counts[value] = (counts[value] ?? 0) + 1;
  }
  var best = newestFirstValues.first;
  var bestCount = counts[best] ?? 0;
  for (final value in newestFirstValues) {
    final c = counts[value] ?? 0;
    if (c > bestCount) {
      best = value;
      bestCount = c;
    }
  }
  return best;
}

List<String> _uniquePrimaryFirst(String primary, List<String> values) {
  final ordered = <String>[primary];
  for (final value in values) {
    if (!ordered.contains(value)) {
      ordered.add(value);
    }
  }
  return ordered;
}

String _formatDistanceLabel(double distanceM) =>
    '${formatNumberValue(distanceM)} m';

/// Mengelompokkan sesi berdasarkan tanggal WIB (terbaru lebih dulu),
/// memberi nomor kronologis Sesi #1..#N (ditampilkan terbaru di atas),
/// serta merangkum setup utama dan pill pembeda (override) untuk sesi campuran.
List<DailyHistoryGroup> groupSessionsByDay(List<ArcherySession> entries) {
  if (entries.isEmpty) {
    return const <DailyHistoryGroup>[];
  }

  final byDate = <String, List<ArcherySession>>{};
  for (final entry in entries) {
    byDate.putIfAbsent(entry.dateWib, () => <ArcherySession>[]).add(entry);
  }

  final sortedDates = byDate.keys.toList()..sort((a, b) => b.compareTo(a));

  return sortedDates.map((dateWib) {
    final dayEntries = List<ArcherySession>.from(byDate[dateWib]!);
    // Urutkan kronologis lama -> baru untuk penomoran Sesi #1..#N
    dayEntries.sort((a, b) {
      final createdCmp = a.createdAt.compareTo(b.createdAt);
      if (createdCmp != 0) {
        return createdCmp;
      }
      return a.id.compareTo(b.id);
    });

    final numberedAsc = <({ArcherySession session, int seq})>[
      for (var i = 0; i < dayEntries.length; i += 1)
        (session: dayEntries[i], seq: i + 1),
    ];

    // Tampilkan terbaru di atas (Sesi #N -> Sesi #1)
    final newestFirst = numberedAsc.reversed.toList();
    final newestSessions = newestFirst.map((item) => item.session).toList();

    final bowValues = newestSessions.map((s) => s.bow).toList();
    final dlValues = newestSessions.map((s) => s.drawLength).toList();
    final techValues = newestSessions.map((s) => s.technique).toList();
    final distValues = newestSessions
        .map((s) => _formatDistanceLabel(s.distanceM))
        .toList();

    final primaryBow = _pickPrimary(bowValues);
    final primaryDl = _pickPrimary(dlValues);
    final primaryTech = _pickPrimary(techValues);
    final primaryDist = _pickPrimary(distValues);

    final uniqueBows = _uniquePrimaryFirst(primaryBow, bowValues);
    final uniqueDls = _uniquePrimaryFirst(primaryDl, dlValues);
    final uniqueTechs = _uniquePrimaryFirst(primaryTech, techValues);
    final uniqueDists = _uniquePrimaryFirst(primaryDist, distValues);

    final bowSummary = uniqueBows.length <= 1
        ? primaryBow
        : '$primaryBow (+${uniqueBows.length - 1} lainnya)';
    final dlSummary = 'DL ${uniqueDls.join(', ')}';
    final techSummary = uniqueTechs.join(', ');
    final distSummary = uniqueDists.join(', ');

    final numberedSessions = newestFirst.map((item) {
      final s = item.session;
      final distLabel = _formatDistanceLabel(s.distanceM);
      final overrides = <String>[
        if (distLabel != primaryDist) distLabel,
        if (s.bow != primaryBow) s.bow,
        if (s.drawLength != primaryDl) 'DL ${s.drawLength}',
        if (s.technique != primaryTech) s.technique,
      ];
      return NumberedDailySession(
        session: s,
        sequenceNumber: item.seq,
        wibClock: formatSessionClockWib(s.createdAt),
        overridePills: overrides,
      );
    }).toList();

    final sessionCount = numberedSessions.length;
    final totalArrows =
        newestSessions.fold<int>(0, (sum, s) => sum + s.arrowCount);
    final totalScore =
        newestSessions.fold<double>(0, (sum, s) => sum + s.totalScore);
    final averagePerSession = sessionCount > 0 ? totalScore / sessionCount : 0.0;
    final averagePerArrow = totalArrows > 0 ? totalScore / totalArrows : 0.0;

    final railParts = extractTimelineRailParts(dateWib);

    return DailyHistoryGroup(
      dateWib: dateWib,
      formattedDate: formatIndonesianDateWib(dateWib),
      railDay: railParts.day,
      railMonth: railParts.month,
      sessions: numberedSessions,
      sessionCount: sessionCount,
      totalArrows: totalArrows,
      totalScore: totalScore,
      averagePerSession: averagePerSession,
      averagePerArrow: averagePerArrow,
      primaryBow: primaryBow,
      bowSummary: bowSummary,
      primaryDrawLength: primaryDl,
      drawLengthSummary: dlSummary,
      primaryTechnique: primaryTech,
      techniqueSummary: techSummary,
      primaryDistanceLabel: primaryDist,
      distanceSummary: distSummary,
    );
  }).toList();
}
