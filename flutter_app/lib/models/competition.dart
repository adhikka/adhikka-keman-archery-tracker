import 'dart:math';

import 'archery_session.dart';

String _randomHex(int length) {
  final rand = Random.secure();
  return List<String>.generate(
    length,
    (_) => rand.nextInt(16).toRadixString(16),
  ).join();
}

const int minCompetitionRounds = 1;
const int maxCompetitionRounds = 500;
const int minCompetitionArrowsPerRound = 1;
const int maxCompetitionArrowsPerRound = 500;

String generateCompetitionId([String? dateWib]) {
  final compactDate = (dateWib ?? getTodayWib()).replaceAll('-', '');
  return 'cmp-$compactDate-${_randomHex(8)}';
}

enum CompetitionFormat {
  cumulativeHitCount('cumulative_hit_count', 'Hitungan Perkenaan Kumulatif'),
  qualificationKnockout(
    'qualification_knockout',
    'Kualifikasi + Gugur Head-to-Head',
  );

  const CompetitionFormat(this.key, this.label);

  final String key;
  final String label;

  static CompetitionFormat fromKey(Object? raw) {
    final s = '$raw'.trim();
    return s == qualificationKnockout.key
        ? qualificationKnockout
        : cumulativeHitCount;
  }
}

enum CompetitionScoringMode {
  hitMiss('hit_miss', 'Hit / Miss (1/0)'),
  targetPoints('target_points', 'Poin Target (0–10)');

  const CompetitionScoringMode(this.key, this.label);

  final String key;
  final String label;

  static CompetitionScoringMode fromKey(Object? raw) {
    final s = '$raw'.trim();
    return s == targetPoints.key ? targetPoints : hitMiss;
  }
}

enum KnockoutMatchRule {
  setSystem('set_system', 'Sistem Set (Target 6 Poin)'),
  singleRoundCumulative(
    'single_round_cumulative',
    'Total Kumulatif (1 Rambahan)',
  );

  const KnockoutMatchRule(this.key, this.label);

  final String key;
  final String label;

  static KnockoutMatchRule fromKey(Object? raw) {
    final s = '$raw'.trim();
    return s == singleRoundCumulative.key ? singleRoundCumulative : setSystem;
  }
}

enum CompetitionStatus {
  upcoming('upcoming', 'Akan Datang'),
  ongoing('ongoing', 'Berlangsung'),
  completed('completed', 'Selesai');

  const CompetitionStatus(this.key, this.label);

  final String key;
  final String label;

  static CompetitionStatus fromKey(Object? raw) {
    return switch ('$raw'.trim()) {
      'ongoing' => ongoing,
      'completed' => completed,
      _ => upcoming,
    };
  }
}

/// Snapshot peserta pertandingan (tanpa alamat Gmail demi privasi papan pertandingan).
class CompetitionParticipant {
  const CompetitionParticipant({
    required this.archerId,
    required this.displayName,
    this.bowName = '',
    this.bowSpec = '',
  });

  final String archerId;
  final String displayName;
  final String bowName;
  final String bowSpec;

  String get initials {
    final words = displayName
        .trim()
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty)
        .toList();
    if (words.isEmpty) {
      return 'P';
    }
    if (words.length == 1) {
      final w = words.first;
      return w.substring(0, w.length >= 2 ? 2 : 1).toUpperCase();
    }
    return '${words[0][0]}${words[1][0]}'.toUpperCase();
  }

  String get bowLabel {
    if (bowName.trim().isEmpty) {
      return 'Busur default';
    }
    return bowSpec.trim().isNotEmpty ? '$bowName · $bowSpec' : bowName;
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'archerId': archerId,
        'displayName': displayName,
        if (bowName.isNotEmpty) 'bowName': bowName,
        if (bowSpec.isNotEmpty) 'bowSpec': bowSpec,
      };

  factory CompetitionParticipant.fromJson(Map<String, dynamic> map) {
    return CompetitionParticipant(
      archerId: (map['archerId'] ?? '').toString().trim(),
      displayName: (map['displayName'] ?? '').toString().trim(),
      bowName: (map['bowName'] ?? '').toString().trim(),
      bowSpec: (map['bowSpec'] ?? '').toString().trim(),
    );
  }
}

class QualificationRoundScore {
  const QualificationRoundScore({
    required this.roundNumber,
    required this.values,
    this.summaryHits,
    this.summaryPoints,
    this.arrowCountOverride,
  });

  final int roundNumber;
  final List<int> values;
  final int? summaryHits;
  final int? summaryPoints;
  final int? arrowCountOverride;

  bool get isSummaryEntry =>
      values.isEmpty && (summaryHits != null || summaryPoints != null);
  int get arrowCount =>
      values.isNotEmpty ? values.length : (arrowCountOverride ?? 0);
  int get hits => values.isNotEmpty
      ? values.where((v) => v > 0).length
      : (summaryHits ?? 0);
  int get points => values.isNotEmpty
      ? values.fold<int>(0, (sum, v) => sum + v)
      : (summaryPoints ?? 0);

  Map<String, dynamic> toJson() => <String, dynamic>{
        'roundNumber': roundNumber,
        'values': values,
        if (summaryHits != null) 'summaryHits': summaryHits,
        if (summaryPoints != null) 'summaryPoints': summaryPoints,
        if (arrowCountOverride != null)
          'arrowCountOverride': arrowCountOverride,
      };

  factory QualificationRoundScore.fromJson(Map<String, dynamic> map) {
    final rawVals = map['values'];
    final vals = rawVals is List<dynamic>
        ? rawVals.map((v) => int.tryParse('$v') ?? 0).toList()
        : <int>[];
    int? parseOptInt(Object? raw) => raw == null ? null : int.tryParse('$raw');
    return QualificationRoundScore(
      roundNumber: int.tryParse('${map['roundNumber'] ?? 1}') ?? 1,
      values: vals,
      summaryHits: parseOptInt(map['summaryHits']),
      summaryPoints: parseOptInt(map['summaryPoints']),
      arrowCountOverride: parseOptInt(map['arrowCountOverride']),
    );
  }
}

class QualificationStanding {
  const QualificationStanding({
    required this.seed,
    required this.participant,
    required this.completedRounds,
    required this.arrowsShot,
    required this.totalHits,
    required this.totalPoints,
    required this.lastRoundTotal,
    required this.primaryTotal,
  });

  final int seed;
  final CompetitionParticipant participant;
  final int completedRounds;
  final int arrowsShot;
  final int totalHits;
  final int totalPoints;
  final int lastRoundTotal;
  final int primaryTotal;
}

class KnockoutSetScore {
  const KnockoutSetScore({
    required this.setNumber,
    required this.scoreA,
    required this.scoreB,
  });

  final int setNumber;
  final int scoreA;
  final int scoreB;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'setNumber': setNumber,
        'scoreA': scoreA,
        'scoreB': scoreB,
      };

  factory KnockoutSetScore.fromJson(Map<String, dynamic> map) {
    return KnockoutSetScore(
      setNumber: int.tryParse('${map['setNumber'] ?? 1}') ?? 1,
      scoreA: int.tryParse('${map['scoreA'] ?? 0}') ?? 0,
      scoreB: int.tryParse('${map['scoreB'] ?? 0}') ?? 0,
    );
  }
}

class KnockoutMatch {
  const KnockoutMatch({
    required this.id,
    required this.roundIndex,
    required this.matchIndex,
    required this.roundLabel,
    this.isBronzeMatch = false,
    this.participantA,
    this.participantB,
    this.seedA,
    this.seedB,
    this.isBye = false,
    this.setScores = const <KnockoutSetScore>[],
    this.cumulativeA,
    this.cumulativeB,
    this.setPointsA = 0,
    this.setPointsB = 0,
    this.shootOffWinnerId,
    this.winnerId,
    this.loserId,
    this.nextWinnerMatchId,
    this.nextWinnerSlot,
    this.nextLoserMatchId,
    this.nextLoserSlot,
  });

  final String id;
  final int roundIndex;
  final int matchIndex;
  final String roundLabel;
  final bool isBronzeMatch;
  final CompetitionParticipant? participantA;
  final CompetitionParticipant? participantB;
  final int? seedA;
  final int? seedB;
  final bool isBye;
  final List<KnockoutSetScore> setScores;
  final int? cumulativeA;
  final int? cumulativeB;
  final int setPointsA;
  final int setPointsB;
  final String? shootOffWinnerId;
  final String? winnerId;
  final String? loserId;
  final String? nextWinnerMatchId;
  final String? nextWinnerSlot;
  final String? nextLoserMatchId;
  final String? nextLoserSlot;

  bool get isCompleted => winnerId != null && winnerId!.isNotEmpty;
  bool get isPlayable =>
      !isBye && participantA != null && participantB != null;

  KnockoutMatch copyWith({
    CompetitionParticipant? participantA,
    bool clearParticipantA = false,
    CompetitionParticipant? participantB,
    bool clearParticipantB = false,
    int? seedA,
    bool clearSeedA = false,
    int? seedB,
    bool clearSeedB = false,
    bool? isBye,
    List<KnockoutSetScore>? setScores,
    int? cumulativeA,
    bool clearCumulativeA = false,
    int? cumulativeB,
    bool clearCumulativeB = false,
    int? setPointsA,
    int? setPointsB,
    String? shootOffWinnerId,
    bool clearShootOffWinnerId = false,
    String? winnerId,
    bool clearWinnerId = false,
    String? loserId,
    bool clearLoserId = false,
  }) {
    return KnockoutMatch(
      id: id,
      roundIndex: roundIndex,
      matchIndex: matchIndex,
      roundLabel: roundLabel,
      isBronzeMatch: isBronzeMatch,
      participantA:
          clearParticipantA ? null : (participantA ?? this.participantA),
      participantB:
          clearParticipantB ? null : (participantB ?? this.participantB),
      seedA: clearSeedA ? null : (seedA ?? this.seedA),
      seedB: clearSeedB ? null : (seedB ?? this.seedB),
      isBye: isBye ?? this.isBye,
      setScores: setScores ?? this.setScores,
      cumulativeA: clearCumulativeA ? null : (cumulativeA ?? this.cumulativeA),
      cumulativeB: clearCumulativeB ? null : (cumulativeB ?? this.cumulativeB),
      setPointsA: setPointsA ?? this.setPointsA,
      setPointsB: setPointsB ?? this.setPointsB,
      shootOffWinnerId: clearShootOffWinnerId
          ? null
          : (shootOffWinnerId ?? this.shootOffWinnerId),
      winnerId: clearWinnerId ? null : (winnerId ?? this.winnerId),
      loserId: clearLoserId ? null : (loserId ?? this.loserId),
      nextWinnerMatchId: nextWinnerMatchId,
      nextWinnerSlot: nextWinnerSlot,
      nextLoserMatchId: nextLoserMatchId,
      nextLoserSlot: nextLoserSlot,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'roundIndex': roundIndex,
        'matchIndex': matchIndex,
        'roundLabel': roundLabel,
        'isBronzeMatch': isBronzeMatch,
        if (participantA != null) 'participantA': participantA!.toJson(),
        if (participantB != null) 'participantB': participantB!.toJson(),
        if (seedA != null) 'seedA': seedA,
        if (seedB != null) 'seedB': seedB,
        'isBye': isBye,
        'setScores': setScores.map((s) => s.toJson()).toList(),
        if (cumulativeA != null) 'cumulativeA': cumulativeA,
        if (cumulativeB != null) 'cumulativeB': cumulativeB,
        'setPointsA': setPointsA,
        'setPointsB': setPointsB,
        if (shootOffWinnerId != null) 'shootOffWinnerId': shootOffWinnerId,
        if (winnerId != null) 'winnerId': winnerId,
        if (loserId != null) 'loserId': loserId,
        if (nextWinnerMatchId != null) 'nextWinnerMatchId': nextWinnerMatchId,
        if (nextWinnerSlot != null) 'nextWinnerSlot': nextWinnerSlot,
        if (nextLoserMatchId != null) 'nextLoserMatchId': nextLoserMatchId,
        if (nextLoserSlot != null) 'nextLoserSlot': nextLoserSlot,
      };

  factory KnockoutMatch.fromJson(Map<String, dynamic> map) {
    final rawSets = map['setScores'];
    final sets = rawSets is List<dynamic>
        ? rawSets
            .whereType<Map<dynamic, dynamic>>()
            .map((m) => KnockoutSetScore.fromJson(Map<String, dynamic>.from(m)))
            .toList()
        : <KnockoutSetScore>[];
    final pA = map['participantA'];
    final pB = map['participantB'];
    int? parseOptInt(Object? raw) => raw == null ? null : int.tryParse('$raw');
    String? parseOptStr(Object? raw) {
      final s = raw?.toString().trim() ?? '';
      return s.isEmpty ? null : s;
    }

    return KnockoutMatch(
      id: (map['id'] ?? '').toString(),
      roundIndex: int.tryParse('${map['roundIndex'] ?? 0}') ?? 0,
      matchIndex: int.tryParse('${map['matchIndex'] ?? 0}') ?? 0,
      roundLabel: (map['roundLabel'] ?? '').toString(),
      isBronzeMatch: map['isBronzeMatch'] == true,
      participantA: pA is Map<dynamic, dynamic>
          ? CompetitionParticipant.fromJson(Map<String, dynamic>.from(pA))
          : null,
      participantB: pB is Map<dynamic, dynamic>
          ? CompetitionParticipant.fromJson(Map<String, dynamic>.from(pB))
          : null,
      seedA: parseOptInt(map['seedA']),
      seedB: parseOptInt(map['seedB']),
      isBye: map['isBye'] == true,
      setScores: sets,
      cumulativeA: parseOptInt(map['cumulativeA']),
      cumulativeB: parseOptInt(map['cumulativeB']),
      setPointsA: int.tryParse('${map['setPointsA'] ?? 0}') ?? 0,
      setPointsB: int.tryParse('${map['setPointsB'] ?? 0}') ?? 0,
      shootOffWinnerId: parseOptStr(map['shootOffWinnerId']),
      winnerId: parseOptStr(map['winnerId']),
      loserId: parseOptStr(map['loserId']),
      nextWinnerMatchId: parseOptStr(map['nextWinnerMatchId']),
      nextWinnerSlot: parseOptStr(map['nextWinnerSlot']),
      nextLoserMatchId: parseOptStr(map['nextLoserMatchId']),
      nextLoserSlot: parseOptStr(map['nextLoserSlot']),
    );
  }
}

class CompetitionPodium {
  const CompetitionPodium({this.first, this.second, this.third});

  final CompetitionParticipant? first;
  final CompetitionParticipant? second;
  final CompetitionParticipant? third;

  bool get hasWinner => first != null;
}

class CompetitionEvent {
  const CompetitionEvent({
    required this.id,
    required this.name,
    required this.dateWib,
    required this.location,
    required this.format,
    required this.scoringMode,
    this.knockoutRule = KnockoutMatchRule.setSystem,
    this.status = CompetitionStatus.upcoming,
    this.roundCount = 6,
    this.arrowsPerRound = 6,
    this.bracketSize = 8,
    this.participants = const <CompetitionParticipant>[],
    this.qualificationScores = const <String, List<QualificationRoundScore>>{},
    this.bracketMatches = const <KnockoutMatch>[],
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String name;
  final String dateWib;
  final String location;
  final CompetitionFormat format;
  final CompetitionScoringMode scoringMode;
  final KnockoutMatchRule knockoutRule;
  final CompetitionStatus status;
  final int roundCount;
  final int arrowsPerRound;
  final int bracketSize;
  final List<CompetitionParticipant> participants;
  final Map<String, List<QualificationRoundScore>> qualificationScores;
  final List<KnockoutMatch> bracketMatches;
  final String createdAt;
  final String updatedAt;

  CompetitionEvent copyWith({
    String? name,
    String? dateWib,
    String? location,
    CompetitionFormat? format,
    CompetitionScoringMode? scoringMode,
    KnockoutMatchRule? knockoutRule,
    CompetitionStatus? status,
    int? roundCount,
    int? arrowsPerRound,
    int? bracketSize,
    List<CompetitionParticipant>? participants,
    Map<String, List<QualificationRoundScore>>? qualificationScores,
    List<KnockoutMatch>? bracketMatches,
    String? updatedAt,
  }) {
    return CompetitionEvent(
      id: id,
      name: name ?? this.name,
      dateWib: dateWib ?? this.dateWib,
      location: location ?? this.location,
      format: format ?? this.format,
      scoringMode: scoringMode ?? this.scoringMode,
      knockoutRule: knockoutRule ?? this.knockoutRule,
      status: status ?? this.status,
      roundCount: roundCount ?? this.roundCount,
      arrowsPerRound: arrowsPerRound ?? this.arrowsPerRound,
      bracketSize: bracketSize ?? this.bracketSize,
      participants: participants ?? this.participants,
      qualificationScores: qualificationScores ?? this.qualificationScores,
      bracketMatches: bracketMatches ?? this.bracketMatches,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'name': name,
        'dateWib': dateWib,
        'location': location,
        'format': format.key,
        'scoringMode': scoringMode.key,
        'knockoutRule': knockoutRule.key,
        'status': status.key,
        'roundCount': roundCount,
        'arrowsPerRound': arrowsPerRound,
        'bracketSize': bracketSize,
        'participants': participants.map((p) => p.toJson()).toList(),
        'qualificationScores': qualificationScores.map(
          (k, v) => MapEntry(k, v.map((r) => r.toJson()).toList()),
        ),
        'bracketMatches': bracketMatches.map((m) => m.toJson()).toList(),
        'createdAt': createdAt,
        'updatedAt': updatedAt,
      };

  factory CompetitionEvent.fromJson(Map<String, dynamic> map) {
    final rawParticipants = map['participants'];
    final participants = rawParticipants is List<dynamic>
        ? rawParticipants
            .whereType<Map<dynamic, dynamic>>()
            .map(
              (m) => CompetitionParticipant.fromJson(
                Map<String, dynamic>.from(m),
              ),
            )
            .where((p) => p.archerId.isNotEmpty)
            .toList()
        : <CompetitionParticipant>[];

    final qualScores = <String, List<QualificationRoundScore>>{};
    final rawQual = map['qualificationScores'];
    if (rawQual is Map<dynamic, dynamic>) {
      rawQual.forEach((key, value) {
        if (value is List<dynamic>) {
          qualScores['$key'] = value
              .whereType<Map<dynamic, dynamic>>()
              .map(
                (m) => QualificationRoundScore.fromJson(
                  Map<String, dynamic>.from(m),
                ),
              )
              .toList();
        }
      });
    }

    final rawMatches = map['bracketMatches'];
    final matches = rawMatches is List<dynamic>
        ? rawMatches
            .whereType<Map<dynamic, dynamic>>()
            .map((m) => KnockoutMatch.fromJson(Map<String, dynamic>.from(m)))
            .toList()
        : <KnockoutMatch>[];

    final nowIso = DateTime.now().toUtc().toIso8601String();
    final createdRaw = (map['createdAt'] ?? '').toString().trim();
    final createdAt = createdRaw.isNotEmpty ? createdRaw : nowIso;
    final updatedRaw = (map['updatedAt'] ?? '').toString().trim();

    return CompetitionEvent(
      id: (map['id'] ?? generateCompetitionId()).toString(),
      name: (map['name'] ?? '').toString().trim(),
      dateWib: (map['dateWib'] ?? getTodayWib()).toString().trim(),
      location: (map['location'] ?? '').toString().trim(),
      format: CompetitionFormat.fromKey(map['format']),
      scoringMode: CompetitionScoringMode.fromKey(map['scoringMode']),
      knockoutRule: KnockoutMatchRule.fromKey(map['knockoutRule']),
      status: CompetitionStatus.fromKey(map['status']),
      roundCount: (int.tryParse('${map['roundCount'] ?? 6}') ?? 6)
          .clamp(minCompetitionRounds, maxCompetitionRounds),
      arrowsPerRound: (int.tryParse('${map['arrowsPerRound'] ?? 6}') ?? 6)
          .clamp(minCompetitionArrowsPerRound, maxCompetitionArrowsPerRound),
      bracketSize: int.tryParse('${map['bracketSize'] ?? 8}') ?? 8,
      participants: participants,
      qualificationScores: qualScores,
      bracketMatches: matches,
      createdAt: createdAt,
      updatedAt: updatedRaw.isNotEmpty ? updatedRaw : createdAt,
    );
  }
}
