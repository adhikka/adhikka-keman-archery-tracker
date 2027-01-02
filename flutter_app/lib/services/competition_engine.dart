import '../models/competition.dart';

/// Mesin perhitungan murni Dart untuk klasemen, seeding, BYE, set-system/kumulatif, & podium.
List<QualificationStanding> computeStandings(CompetitionEvent event) {
  final rows = <QualificationStanding>[];
  final orderMap = <String, int>{};

  for (var i = 0; i < event.participants.length; i += 1) {
    final p = event.participants[i];
    orderMap[p.archerId] = i;
    final rounds = List<QualificationRoundScore>.from(
      event.qualificationScores[p.archerId] ?? const <QualificationRoundScore>[],
    )..sort((a, b) => a.roundNumber.compareTo(b.roundNumber));

    final arrowsShot = rounds.fold<int>(0, (s, r) => s + r.arrowCount);
    final totalHits = rounds.fold<int>(0, (s, r) => s + r.hits);
    final totalPoints = rounds.fold<int>(0, (s, r) => s + r.points);
    final lastRoundTotal = rounds.isEmpty
        ? 0
        : (event.scoringMode == CompetitionScoringMode.hitMiss
            ? rounds.last.hits
            : rounds.last.points);
    final primaryTotal = event.scoringMode == CompetitionScoringMode.hitMiss
        ? totalHits
        : totalPoints;

    rows.add(
      QualificationStanding(
        seed: 0,
        participant: p,
        completedRounds: rounds.length,
        arrowsShot: arrowsShot,
        totalHits: totalHits,
        totalPoints: totalPoints,
        lastRoundTotal: lastRoundTotal,
        primaryTotal: primaryTotal,
      ),
    );
  }

  rows.sort((a, b) {
    if (event.scoringMode == CompetitionScoringMode.targetPoints) {
      final ptsCmp = b.totalPoints.compareTo(a.totalPoints);
      if (ptsCmp != 0) return ptsCmp;
      final hitsCmp = b.totalHits.compareTo(a.totalHits);
      if (hitsCmp != 0) return hitsCmp;
    } else {
      final hitsCmp = b.totalHits.compareTo(a.totalHits);
      if (hitsCmp != 0) return hitsCmp;
    }
    final lastCmp = b.lastRoundTotal.compareTo(a.lastRoundTotal);
    if (lastCmp != 0) return lastCmp;
    return (orderMap[a.participant.archerId] ?? 0)
        .compareTo(orderMap[b.participant.archerId] ?? 0);
  });

  return <QualificationStanding>[
    for (var i = 0; i < rows.length; i += 1)
      QualificationStanding(
        seed: i + 1,
        participant: rows[i].participant,
        completedRounds: rows[i].completedRounds,
        arrowsShot: rows[i].arrowsShot,
        totalHits: rows[i].totalHits,
        totalPoints: rows[i].totalPoints,
        lastRoundTotal: rows[i].lastRoundTotal,
        primaryTotal: rows[i].primaryTotal,
      ),
  ];
}

int resolveBracketSize(int requestedSize, int participantCount) {
  if (participantCount <= 2) {
    return 2;
  }
  final effective = participantCount < requestedSize
      ? participantCount
      : requestedSize;
  if (effective <= 4) {
    return 4;
  }
  if (effective <= 8) {
    return 8;
  }
  return 16;
}

List<(int, int)> _seedPairs(int bracketSize) {
  return switch (bracketSize) {
    2 => const <(int, int)>[(1, 2)],
    4 => const <(int, int)>[(1, 4), (3, 2)],
    8 => const <(int, int)>[(1, 8), (4, 5), (3, 6), (2, 7)],
    _ => const <(int, int)>[
        (1, 16),
        (8, 9),
        (5, 12),
        (4, 13),
        (3, 14),
        (6, 11),
        (7, 10),
        (2, 15),
      ],
  };
}

String _roundLabelForSize(int remainingCompetitors) {
  return switch (remainingCompetitors) {
    2 => 'Final',
    4 => 'Semifinal',
    8 => 'Perempat Final',
    _ => 'Babak 16 Besar',
  };
}

/// Menghasilkan bagan gugur head-to-head dengan seeding standar, BYE otomatis, dan Perebutan Juara 3.
List<KnockoutMatch> generateKnockoutBracket(
  CompetitionEvent event,
  List<QualificationStanding> standings,
) {
  if (standings.length < 2) {
    return const <KnockoutMatch>[];
  }
  final size = resolveBracketSize(event.bracketSize, standings.length);
  final seeded = standings.take(size).toList();
  final pairs = _seedPairs(size);

  final totalRounds = switch (size) {
    2 => 1,
    4 => 2,
    8 => 3,
    _ => 4,
  };

  final matches = <KnockoutMatch>[];
  final roundIds = <List<String>>[];

  for (var r = 0; r < totalRounds; r += 1) {
    final count = size >> (r + 1);
    final label = _roundLabelForSize(size >> r);
    final ids = List<String>.generate(count, (m) => 'r${r}_m$m');
    roundIds.add(ids);

    for (var m = 0; m < count; m += 1) {
      final isFinal = r == totalRounds - 1;
      final isSemi = totalRounds >= 2 && r == totalRounds - 2;
      final nextWinnerId = isFinal ? null : 'r${r + 1}_m${m ~/ 2}';
      final nextWinnerSlot = isFinal ? null : (m.isEven ? 'A' : 'B');
      final nextLoserId = isSemi ? 'bronze' : null;
      final nextLoserSlot = isSemi ? (m == 0 ? 'A' : 'B') : null;

      if (r == 0) {
        final (seedA, seedB) = pairs[m];
        final stA = seedA <= seeded.length ? seeded[seedA - 1] : null;
        final stB = seedB <= seeded.length ? seeded[seedB - 1] : null;
        final isBye = stA != null && stB == null;
        matches.add(
          KnockoutMatch(
            id: ids[m],
            roundIndex: r,
            matchIndex: m,
            roundLabel: label,
            participantA: stA?.participant,
            participantB: stB?.participant,
            seedA: stA?.seed,
            seedB: stB?.seed,
            isBye: isBye,
            winnerId: isBye ? stA.participant.archerId : null,
            nextWinnerMatchId: nextWinnerId,
            nextWinnerSlot: nextWinnerSlot,
            nextLoserMatchId: nextLoserId,
            nextLoserSlot: nextLoserSlot,
          ),
        );
      } else {
        matches.add(
          KnockoutMatch(
            id: ids[m],
            roundIndex: r,
            matchIndex: m,
            roundLabel: label,
            nextWinnerMatchId: nextWinnerId,
            nextWinnerSlot: nextWinnerSlot,
            nextLoserMatchId: nextLoserId,
            nextLoserSlot: nextLoserSlot,
          ),
        );
      }
    }
  }

  if (size >= 4) {
    matches.add(
      KnockoutMatch(
        id: 'bronze',
        roundIndex: totalRounds - 1,
        matchIndex: 1,
        roundLabel: 'Perebutan Juara 3',
        isBronzeMatch: true,
      ),
    );
  }

  // Propagasikan semua BYE babak 1 ke babak selanjutnya.
  var working = matches;
  for (final match in matches.where((m) => m.roundIndex == 0 && m.isBye)) {
    working = _propagateMatchParticipants(working, match);
  }
  return working;
}

({int setPointsA, int setPointsB, String? winnerId, bool needsShootOff})
    evaluateSetSystemMatch({
  required List<KnockoutSetScore> setScores,
  required String? archerAId,
  required String? archerBId,
  String? shootOffWinnerId,
}) {
  var ptsA = 0;
  var ptsB = 0;
  for (final set in setScores) {
    if (set.scoreA > set.scoreB) {
      ptsA += 2;
    } else if (set.scoreB > set.scoreA) {
      ptsB += 2;
    } else {
      ptsA += 1;
      ptsB += 1;
    }
    if (ptsA >= 6 && ptsA > ptsB) {
      return (
        setPointsA: ptsA,
        setPointsB: ptsB,
        winnerId: archerAId,
        needsShootOff: false,
      );
    }
    if (ptsB >= 6 && ptsB > ptsA) {
      return (
        setPointsA: ptsA,
        setPointsB: ptsB,
        winnerId: archerBId,
        needsShootOff: false,
      );
    }
  }

  if (ptsA == 5 && ptsB == 5) {
    if (shootOffWinnerId != null && shootOffWinnerId == archerAId) {
      return (
        setPointsA: 6,
        setPointsB: 5,
        winnerId: archerAId,
        needsShootOff: false,
      );
    }
    if (shootOffWinnerId != null && shootOffWinnerId == archerBId) {
      return (
        setPointsA: 5,
        setPointsB: 6,
        winnerId: archerBId,
        needsShootOff: false,
      );
    }
    return (
      setPointsA: ptsA,
      setPointsB: ptsB,
      winnerId: null,
      needsShootOff: true,
    );
  }

  return (
    setPointsA: ptsA,
    setPointsB: ptsB,
    winnerId: null,
    needsShootOff: false,
  );
}

({String? winnerId, bool needsShootOff}) evaluateSingleRoundMatch({
  required int cumulativeA,
  required int cumulativeB,
  required String? archerAId,
  required String? archerBId,
  String? shootOffWinnerId,
}) {
  if (cumulativeA > cumulativeB) {
    return (winnerId: archerAId, needsShootOff: false);
  }
  if (cumulativeB > cumulativeA) {
    return (winnerId: archerBId, needsShootOff: false);
  }
  if (shootOffWinnerId != null &&
      (shootOffWinnerId == archerAId || shootOffWinnerId == archerBId)) {
    return (winnerId: shootOffWinnerId, needsShootOff: false);
  }
  return (winnerId: null, needsShootOff: true);
}

CompetitionEvent saveQualificationRound(
  CompetitionEvent event,
  String archerId,
  QualificationRoundScore round,
) {
  final nextMap = <String, List<QualificationRoundScore>>{};
  event.qualificationScores.forEach((k, v) {
    nextMap[k] = List<QualificationRoundScore>.from(v);
  });

  final list = nextMap[archerId] ?? <QualificationRoundScore>[];
  final idx = list.indexWhere((r) => r.roundNumber == round.roundNumber);
  if (idx >= 0) {
    list[idx] = round;
  } else {
    list.add(round);
  }
  list.sort((a, b) => a.roundNumber.compareTo(b.roundNumber));
  nextMap[archerId] = list;

  var nextStatus = event.status == CompetitionStatus.upcoming
      ? CompetitionStatus.ongoing
      : event.status;

  if (event.format == CompetitionFormat.cumulativeHitCount &&
      event.participants.isNotEmpty) {
    final allDone = event.participants.every(
      (p) => (nextMap[p.archerId]?.length ?? 0) >= event.roundCount,
    );
    if (allDone) {
      nextStatus = CompetitionStatus.completed;
    }
  }

  return event.copyWith(
    qualificationScores: nextMap,
    status: nextStatus,
    updatedAt: DateTime.now().toUtc().toIso8601String(),
  );
}

List<KnockoutMatch> _propagateMatchParticipants(
  List<KnockoutMatch> matches,
  KnockoutMatch source,
) {
  final updated = List<KnockoutMatch>.from(matches);
  final winnerParticipant = source.winnerId == source.participantA?.archerId
      ? source.participantA
      : source.winnerId == source.participantB?.archerId
          ? source.participantB
          : null;
  final winnerSeed = source.winnerId == source.participantA?.archerId
      ? source.seedA
      : source.winnerId == source.participantB?.archerId
          ? source.seedB
          : null;

  final loserParticipant = source.loserId == source.participantA?.archerId
      ? source.participantA
      : source.loserId == source.participantB?.archerId
          ? source.participantB
          : null;
  final loserSeed = source.loserId == source.participantA?.archerId
      ? source.seedA
      : source.loserId == source.participantB?.archerId
          ? source.seedB
          : null;

  if (source.nextWinnerMatchId != null && winnerParticipant != null) {
    final nextIdx =
        updated.indexWhere((m) => m.id == source.nextWinnerMatchId);
    if (nextIdx >= 0) {
      final target = updated[nextIdx];
      updated[nextIdx] = source.nextWinnerSlot == 'A'
          ? target.copyWith(
              participantA: winnerParticipant,
              seedA: winnerSeed,
            )
          : target.copyWith(
              participantB: winnerParticipant,
              seedB: winnerSeed,
            );
    }
  }

  if (source.nextLoserMatchId != null && loserParticipant != null) {
    final nextIdx = updated.indexWhere((m) => m.id == source.nextLoserMatchId);
    if (nextIdx >= 0) {
      final target = updated[nextIdx];
      updated[nextIdx] = source.nextLoserSlot == 'A'
          ? target.copyWith(
              participantA: loserParticipant,
              seedA: loserSeed,
            )
          : target.copyWith(
              participantB: loserParticipant,
              seedB: loserSeed,
            );
    }
  }

  return updated;
}

/// Menerapkan hasil laga, memajukan pemenang/kalah Semifinal, & menandai acara Selesai otomatis.
CompetitionEvent applyMatchResult(
  CompetitionEvent event,
  KnockoutMatch updatedMatch,
) {
  final matches = List<KnockoutMatch>.from(event.bracketMatches);
  final idx = matches.indexWhere((m) => m.id == updatedMatch.id);
  if (idx < 0) {
    return event;
  }
  matches[idx] = updatedMatch;
  final propagated = _propagateMatchParticipants(matches, updatedMatch);

  final finalMatch = propagated.cast<KnockoutMatch?>().firstWhere(
        (m) => m != null && !m.isBronzeMatch && m.nextWinnerMatchId == null,
        orElse: () => null,
      );
  final bronzeMatch = propagated.cast<KnockoutMatch?>().firstWhere(
        (m) => m != null && m.isBronzeMatch,
        orElse: () => null,
      );
  final bronzePending = bronzeMatch != null &&
      bronzeMatch.participantA != null &&
      bronzeMatch.participantB != null &&
      !bronzeMatch.isCompleted;

  final isAllDone =
      finalMatch != null && finalMatch.isCompleted && !bronzePending;

  return event.copyWith(
    bracketMatches: propagated,
    status: isAllDone ? CompetitionStatus.completed : CompetitionStatus.ongoing,
    updatedAt: DateTime.now().toUtc().toIso8601String(),
  );
}

CompetitionPodium computePodium(CompetitionEvent event) {
  if (event.format == CompetitionFormat.cumulativeHitCount) {
    final standings = computeStandings(event);
    final hasAnyScore = standings.any((s) => s.completedRounds > 0);
    if (!hasAnyScore) {
      return const CompetitionPodium();
    }
    return CompetitionPodium(
      first: standings.isNotEmpty ? standings[0].participant : null,
      second: standings.length > 1 ? standings[1].participant : null,
      third: standings.length > 2 ? standings[2].participant : null,
    );
  }

  final finalMatch = event.bracketMatches.cast<KnockoutMatch?>().firstWhere(
        (m) => m != null && !m.isBronzeMatch && m.nextWinnerMatchId == null,
        orElse: () => null,
      );
  if (finalMatch == null || !finalMatch.isCompleted) {
    return const CompetitionPodium();
  }
  final first = finalMatch.winnerId == finalMatch.participantA?.archerId
      ? finalMatch.participantA
      : finalMatch.participantB;
  final second = finalMatch.winnerId == finalMatch.participantA?.archerId
      ? finalMatch.participantB
      : finalMatch.participantA;

  final bronzeMatch = event.bracketMatches.cast<KnockoutMatch?>().firstWhere(
        (m) => m != null && m.isBronzeMatch,
        orElse: () => null,
      );
  CompetitionParticipant? third;
  if (bronzeMatch != null) {
    if (bronzeMatch.isCompleted) {
      third = bronzeMatch.winnerId == bronzeMatch.participantA?.archerId
          ? bronzeMatch.participantA
          : bronzeMatch.participantB;
    } else if (bronzeMatch.participantA != null &&
        bronzeMatch.participantB == null) {
      third = bronzeMatch.participantA;
    } else if (bronzeMatch.participantB != null &&
        bronzeMatch.participantA == null) {
      third = bronzeMatch.participantB;
    }
  }

  return CompetitionPodium(first: first, second: second, third: third);
}

/// Menambahkan peserta baru ke pertandingan yang belum selesai (tanpa duplikasi & tanpa menghapus bagan berjalan).
CompetitionEvent addCompetitionParticipants(
  CompetitionEvent event,
  List<CompetitionParticipant> additions,
) {
  if (event.status == CompetitionStatus.completed || additions.isEmpty) {
    return event;
  }
  final seenIds = event.participants.map((p) => p.archerId).toSet();
  final uniqueNew = <CompetitionParticipant>[];
  for (final p in additions) {
    if (p.archerId.trim().isEmpty || seenIds.contains(p.archerId)) {
      continue;
    }
    seenIds.add(p.archerId);
    uniqueNew.add(p);
  }
  if (uniqueNew.isEmpty) {
    return event;
  }
  return event.copyWith(
    participants: <CompetitionParticipant>[...event.participants, ...uniqueNew],
    updatedAt: DateTime.now().toUtc().toIso8601String(),
  );
}
