import 'dart:math';

const String defaultModule = 'traditional_archery';
const String defaultBow = 'laminated Turkish bow / Allawn Archery';
const String defaultDrawLength = '28"';
const String defaultTechnique = 'thumb-draw';

const List<String> techniqueOptions = <String>[
  'thumb-draw',
  'Mediterranean',
  'Slavic',
  'pinch-draw',
];

const List<String> drawLengthPresets = <String>['26"', '27"', '28"', '29"', '30"'];
const List<int> distancePresets = <int>[10, 18, 25, 30, 50];
const int maxArrowsPerSession = 36;
const int minArrowScore = 0;
const int maxArrowScore = 10;
const List<int> arrowCountPresets = <int>[3, 6, 12, 18, 30, 36];

/// Mengembalikan tanggal saat ini dalam zona waktu WIB (UTC+7), format YYYY-MM-DD.
/// WIB tidak menggunakan DST sehingga offset UTC+7 selalu akurat di semua perangkat.
String getTodayWib([DateTime? now]) {
  final utc = (now ?? DateTime.now()).toUtc();
  final wib = utc.add(const Duration(hours: 7));
  final y = wib.year.toString().padLeft(4, '0');
  final m = wib.month.toString().padLeft(2, '0');
  final d = wib.day.toString().padLeft(2, '0');
  return '$y-$m-$d';
}

String getDateDaysAgoWib(int daysAgo, [DateTime? now]) {
  final utc = (now ?? DateTime.now()).toUtc();
  return getTodayWib(utc.subtract(Duration(days: daysAgo)));
}

double parseDrawLengthInches(Object? raw) {
  if (raw is num && raw.isFinite) {
    return raw.toDouble();
  }
  final match = RegExp(r'\d+(?:[.,]\d+)?').firstMatch('${raw ?? ''}');
  if (match == null) {
    return 28;
  }
  final parsed = double.tryParse(match.group(0)!.replaceAll(',', '.'));
  return (parsed != null && parsed.isFinite) ? parsed : 28;
}

String formatDrawLength(Object? raw) {
  final numVal = parseDrawLengthInches(raw);
  if (numVal == numVal.roundToDouble()) {
    return '${numVal.round()}"';
  }
  return '${numVal.toStringAsFixed(1)}"';
}

String formatNumberValue(double value) {
  if (value == value.roundToDouble()) {
    return value.round().toString();
  }
  return value.toStringAsFixed(1);
}

/// Format angka desimal bergaya Indonesia (koma sebagai pemisah desimal).
String formatDecimalId(double value, {int decimals = 2}) {
  return value.toStringAsFixed(decimals).replaceAll('.', ',');
}

String createEntryId([String? dateWib]) {
  final compactDate = (dateWib ?? getTodayWib()).replaceAll('-', '');
  final rand = Random.secure();
  final hex = List<String>.generate(
    8,
    (_) => rand.nextInt(16).toRadixString(16),
  ).join();
  return 'arc-$compactDate-$hex';
}

class ArcherySession {
  const ArcherySession({
    required this.id,
    required this.dateWib,
    required this.bow,
    required this.drawLength,
    required this.technique,
    required this.distanceM,
    required this.arrowCount,
    required this.totalScore,
    this.arrowScores = const <int>[],
    this.status = 'logged',
    this.sanitizedFlag = true,
    this.notes = '',
    required this.createdAt,
  });

  final String id;
  final String dateWib;
  final String bow;
  final String drawLength;
  final String technique;
  final double distanceM;
  final int arrowCount;
  final double totalScore;
  final List<int> arrowScores;
  final String status;
  final bool sanitizedFlag;
  final String notes;
  final String createdAt;

  double get averagePerArrow => arrowCount > 0 ? totalScore / arrowCount : 0;

  ArcherySession copyWith({
    String? id,
    String? dateWib,
    String? bow,
    String? drawLength,
    String? technique,
    double? distanceM,
    int? arrowCount,
    double? totalScore,
    List<int>? arrowScores,
    String? status,
    bool? sanitizedFlag,
    String? notes,
    String? createdAt,
  }) {
    return ArcherySession(
      id: id ?? this.id,
      dateWib: dateWib ?? this.dateWib,
      bow: bow ?? this.bow,
      drawLength: drawLength ?? this.drawLength,
      technique: technique ?? this.technique,
      distanceM: distanceM ?? this.distanceM,
      arrowCount: arrowCount ?? this.arrowCount,
      totalScore: totalScore ?? this.totalScore,
      arrowScores: arrowScores ?? this.arrowScores,
      status: status ?? this.status,
      sanitizedFlag: sanitizedFlag ?? this.sanitizedFlag,
      notes: notes ?? this.notes,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  /// Kompatibel penuh dengan format Backup JSON versi web.
  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'dateWib': dateWib,
      'bow': bow,
      'drawLength': drawLength,
      'technique': technique,
      'distanceM': distanceM == distanceM.roundToDouble()
          ? distanceM.round()
          : distanceM,
      'arrowCount': arrowCount,
      'totalScore': totalScore == totalScore.roundToDouble()
          ? totalScore.round()
          : totalScore,
      if (arrowScores.isNotEmpty) 'arrowScores': List<int>.from(arrowScores),
      'status': status,
      'sanitizedFlag': sanitizedFlag,
      'notes': notes,
      'createdAt': createdAt,
    };
  }

  factory ArcherySession.fromJson(Map<String, dynamic> json) {
    final fallbackDate = getTodayWib();
    final rawDate = '${json['dateWib'] ?? ''}'.trim();
    final validDate = RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(rawDate)
        ? rawDate
        : fallbackDate;

    final rawDistance = json['distanceM'];
    final distance = rawDistance is num
        ? rawDistance.toDouble()
        : (double.tryParse('$rawDistance') ?? 18);

    final rawArrows = json['arrowCount'];
    final arrows = rawArrows is num
        ? rawArrows.round()
        : (int.tryParse('$rawArrows') ?? 6);

    final rawScore = json['totalScore'];
    final score = rawScore is num
        ? rawScore.toDouble()
        : (double.tryParse('$rawScore') ?? 0);

    final rawArrowScores = json['arrowScores'];
    final parsedScores = <int>[];
    if (rawArrowScores is List) {
      for (final item in rawArrowScores) {
        if (parsedScores.length >= maxArrowsPerSession) {
          break;
        }
        int? val;
        if (item is int) {
          val = item;
        } else if (item is num && item.isFinite && item == item.roundToDouble()) {
          val = item.round();
        } else if (item is String) {
          final parsed = int.tryParse(item.trim());
          if (parsed != null) {
            val = parsed;
          }
        }
        if (val != null && val >= minArrowScore && val <= maxArrowScore) {
          parsedScores.add(val);
        }
      }
    }

    final hasScores = parsedScores.isNotEmpty;
    final effectiveArrowCount =
        hasScores ? parsedScores.length : (arrows > 0 ? arrows : 1);
    final effectiveTotalScore = hasScores
        ? parsedScores.fold<int>(0, (sum, s) => sum + s).toDouble()
        : (score >= 0 ? score : 0.0);

    return ArcherySession(
      id: '${json['id'] ?? createEntryId(validDate)}',
      dateWib: validDate,
      bow: '${json['bow'] ?? defaultBow}'.trim().isEmpty
          ? defaultBow
          : '${json['bow']}'.trim(),
      drawLength: formatDrawLength(json['drawLength'] ?? defaultDrawLength),
      technique: '${json['technique'] ?? defaultTechnique}'.trim().isEmpty
          ? defaultTechnique
          : '${json['technique']}'.trim(),
      distanceM: distance > 0 ? distance : 18,
      arrowCount: effectiveArrowCount,
      totalScore: effectiveTotalScore,
      arrowScores: hasScores ? List<int>.unmodifiable(parsedScores) : const <int>[],
      status: '${json['status'] ?? 'logged'}'.trim().isEmpty
          ? 'logged'
          : '${json['status']}'.trim(),
      sanitizedFlag: true,
      notes: '${json['notes'] ?? ''}',
      createdAt: '${json['createdAt'] ?? '${validDate}T08:00:00+07:00'}',
    );
  }
}
