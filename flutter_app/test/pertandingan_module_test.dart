import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tracker/main.dart';
import 'package:tracker/models/archer_profile.dart';
import 'package:tracker/models/competition.dart';
import 'package:tracker/services/competition_engine.dart';
import 'package:tracker/services/storage_service.dart';

List<ArcherProfile> _sampleArchers(int count) {
  const names = <String>[
    'Ahmad Fauzan',
    'Budi Santoso',
    'Citra Dewi',
    'Dimas Pratama',
    'Eka Putra',
    'Fajar Rahman',
    'Gita Lestari',
    'Hendra Wijaya',
  ];
  return List<ArcherProfile>.generate(count, (i) {
    final name = names[i % names.length];
    final slug = name.toLowerCase().replaceAll(' ', '.');
    return ArcherProfile(
      id: 'arc-${i + 1}',
      name: name,
      gmail: '$slug@gmail.com',
      bows: <ArcherBow>[
        ArcherBow(
          id: 'bow-${i + 1}-a',
          name: 'Turkish Bow ${i + 1}',
          drawWeightLb: 35 + i.toDouble(),
          drawLengthIn: 28,
        ),
        ArcherBow(
          id: 'bow-${i + 1}-b',
          name: 'Crimean Tatar ${i + 1}',
          drawWeightLb: 40,
          drawLengthIn: 29,
        ),
      ],
      createdAt: '2027-01-01T00:00:00Z',
      updatedAt: '2027-01-01T00:00:00Z',
    );
  });
}

List<CompetitionParticipant> _participantsFrom(List<ArcherProfile> archers) {
  return archers
      .map(
        (a) => CompetitionParticipant(
          archerId: a.id,
          displayName: a.name,
          bowName: a.bows.first.name,
          bowSpec: a.bows.first.specSummary,
        ),
      )
      .toList();
}

CompetitionEvent _baseEvent({
  String id = 'cmp-test-01',
  CompetitionFormat format = CompetitionFormat.qualificationKnockout,
  CompetitionScoringMode scoringMode = CompetitionScoringMode.hitMiss,
  KnockoutMatchRule knockoutRule = KnockoutMatchRule.setSystem,
  int roundCount = 1,
  int arrowsPerRound = 3,
  int bracketSize = 4,
  required List<CompetitionParticipant> participants,
}) {
  return CompetitionEvent(
    id: id,
    name: 'Latber Keman Cup',
    dateWib: '2027-01-10',
    location: 'Lapangan Senayan',
    format: format,
    scoringMode: scoringMode,
    knockoutRule: knockoutRule,
    roundCount: roundCount,
    arrowsPerRound: arrowsPerRound,
    bracketSize: bracketSize,
    participants: participants,
    createdAt: '2027-01-01T00:00:00Z',
    updatedAt: '2027-01-01T00:00:00Z',
  );
}

void main() {
  group('CompetitionEngine unit tests', () {
    test('computeStandings ranks hitMiss and targetPoints with tie-breakers', () {
      final participants = _participantsFrom(_sampleArchers(3));
      var hitEvent = _baseEvent(
        format: CompetitionFormat.cumulativeHitCount,
        scoringMode: CompetitionScoringMode.hitMiss,
        roundCount: 2,
        arrowsPerRound: 3,
        participants: participants,
      );
      // A: 2 + 1 = 3 hits (last 1)
      hitEvent = saveQualificationRound(
        hitEvent,
        'arc-1',
        const QualificationRoundScore(roundNumber: 1, values: <int>[1, 1, 0]),
      );
      hitEvent = saveQualificationRound(
        hitEvent,
        'arc-1',
        const QualificationRoundScore(roundNumber: 2, values: <int>[1, 0, 0]),
      );
      // B: 1 + 2 = 3 hits (last 2) -> wins tie-breaker over A
      hitEvent = saveQualificationRound(
        hitEvent,
        'arc-2',
        const QualificationRoundScore(roundNumber: 1, values: <int>[1, 0, 0]),
      );
      hitEvent = saveQualificationRound(
        hitEvent,
        'arc-2',
        const QualificationRoundScore(roundNumber: 2, values: <int>[1, 1, 0]),
      );
      // C: 1 + 1 = 2 hits
      hitEvent = saveQualificationRound(
        hitEvent,
        'arc-3',
        const QualificationRoundScore(roundNumber: 1, values: <int>[0, 1, 0]),
      );
      hitEvent = saveQualificationRound(
        hitEvent,
        'arc-3',
        const QualificationRoundScore(roundNumber: 2, values: <int>[1, 0, 0]),
      );

      final hitStandings = computeStandings(hitEvent);
      expect(hitStandings.map((s) => s.participant.archerId).toList(),
          <String>['arc-2', 'arc-1', 'arc-3']);
      expect(hitStandings.first.primaryTotal, 3);
      expect(hitEvent.status, CompetitionStatus.completed);

      var ptsEvent = _baseEvent(
        format: CompetitionFormat.cumulativeHitCount,
        scoringMode: CompetitionScoringMode.targetPoints,
        roundCount: 1,
        arrowsPerRound: 3,
        participants: participants,
      );
      // A: 10+10+0 = 20 pts, 2 hits
      ptsEvent = saveQualificationRound(
        ptsEvent,
        'arc-1',
        const QualificationRoundScore(roundNumber: 1, values: <int>[10, 10, 0]),
      );
      // B: 7+7+6 = 20 pts, 3 hits -> wins tie-breaker on hits
      ptsEvent = saveQualificationRound(
        ptsEvent,
        'arc-2',
        const QualificationRoundScore(roundNumber: 1, values: <int>[7, 7, 6]),
      );
      // C: 9+8+8 = 25 pts -> #1
      ptsEvent = saveQualificationRound(
        ptsEvent,
        'arc-3',
        const QualificationRoundScore(roundNumber: 1, values: <int>[9, 8, 8]),
      );
      final ptsStandings = computeStandings(ptsEvent);
      expect(ptsStandings.map((s) => s.participant.archerId).toList(),
          <String>['arc-3', 'arc-2', 'arc-1']);
      expect(ptsStandings.first.primaryTotal, 25);
    });

    test('generateKnockoutBracket handles seeding and auto-BYE for 3, 5, 6, 8 archers', () {
      for (final count in <int>[3, 5, 6, 8]) {
        final participants = _participantsFrom(_sampleArchers(count));
        final event = _baseEvent(
          bracketSize: count <= 4 ? 4 : 8,
          participants: participants,
        );
        final standings = computeStandings(event);
        final bracket = generateKnockoutBracket(event, standings);

        final round0 = bracket.where((m) => m.roundIndex == 0).toList();
        final expectedSize = count <= 4 ? 4 : 8;
        expect(round0.length, expectedSize ~/ 2);
        expect(bracket.any((m) => m.isBronzeMatch), isTrue);

        final expectedByes = expectedSize - count;
        final actualByes = round0.where((m) => m.isBye).length;
        expect(actualByes, expectedByes);

        // Ensure every BYE winner was propagated into round 1
        for (final bye in round0.where((m) => m.isBye)) {
          final target =
              bracket.firstWhere((m) => m.id == bye.nextWinnerMatchId);
          final landed = bye.nextWinnerSlot == 'A'
              ? target.participantA?.archerId
              : target.participantB?.archerId;
          expect(landed, bye.winnerId);
        }
      }
    });

    test('evaluateSetSystemMatch detects 6-2 win and 5-5 shoot-off', () {
      final winResult = evaluateSetSystemMatch(
        setScores: const <KnockoutSetScore>[
          KnockoutSetScore(setNumber: 1, scoreA: 28, scoreB: 25), // 2-0
          KnockoutSetScore(setNumber: 2, scoreA: 27, scoreB: 27), // 3-1
          KnockoutSetScore(setNumber: 3, scoreA: 26, scoreB: 26), // 4-2
          KnockoutSetScore(setNumber: 4, scoreA: 29, scoreB: 24), // 6-2
        ],
        archerAId: 'a',
        archerBId: 'b',
      );
      expect(winResult.setPointsA, 6);
      expect(winResult.setPointsB, 2);
      expect(winResult.winnerId, 'a');
      expect(winResult.needsShootOff, isFalse);

      final tieSets = const <KnockoutSetScore>[
        KnockoutSetScore(setNumber: 1, scoreA: 28, scoreB: 25), // 2-0
        KnockoutSetScore(setNumber: 2, scoreA: 24, scoreB: 28), // 2-2
        KnockoutSetScore(setNumber: 3, scoreA: 27, scoreB: 27), // 3-3
        KnockoutSetScore(setNumber: 4, scoreA: 28, scoreB: 26), // 5-3
        KnockoutSetScore(setNumber: 5, scoreA: 25, scoreB: 29), // 5-5
      ];
      final needSo = evaluateSetSystemMatch(
        setScores: tieSets,
        archerAId: 'a',
        archerBId: 'b',
      );
      expect(needSo.setPointsA, 5);
      expect(needSo.setPointsB, 5);
      expect(needSo.winnerId, isNull);
      expect(needSo.needsShootOff, isTrue);

      final resolvedSo = evaluateSetSystemMatch(
        setScores: tieSets,
        archerAId: 'a',
        archerBId: 'b',
        shootOffWinnerId: 'b',
      );
      expect(resolvedSo.setPointsA, 5);
      expect(resolvedSo.setPointsB, 6);
      expect(resolvedSo.winnerId, 'b');
      expect(resolvedSo.needsShootOff, isFalse);
    });

    test('evaluateSingleRoundMatch handles regular winner and shoot-off', () {
      final win = evaluateSingleRoundMatch(
        cumulativeA: 54,
        cumulativeB: 51,
        archerAId: 'a',
        archerBId: 'b',
      );
      expect(win.winnerId, 'a');
      expect(win.needsShootOff, isFalse);

      final tied = evaluateSingleRoundMatch(
        cumulativeA: 50,
        cumulativeB: 50,
        archerAId: 'a',
        archerBId: 'b',
      );
      expect(tied.winnerId, isNull);
      expect(tied.needsShootOff, isTrue);

      final resolved = evaluateSingleRoundMatch(
        cumulativeA: 50,
        cumulativeB: 50,
        archerAId: 'a',
        archerBId: 'b',
        shootOffWinnerId: 'b',
      );
      expect(resolved.winnerId, 'b');
      expect(resolved.needsShootOff, isFalse);
    });

    test('applyMatchResult and computePodium handle 3-archer BYE Bronze fallback', () {
      final participants = _participantsFrom(_sampleArchers(3));
      var event = _baseEvent(bracketSize: 4, participants: participants);
      final bracket = generateKnockoutBracket(event, computeStandings(event));
      event = event.copyWith(bracketMatches: bracket);

      // Seed 1 has BYE to Final; play Semifinal r0_m1 (arc-3 vs arc-2)
      final sf2 = event.bracketMatches.firstWhere((m) => m.id == 'r0_m1');
      event = applyMatchResult(
        event,
        sf2.copyWith(
          setPointsA: 6,
          setPointsB: 0,
          winnerId: sf2.participantA!.archerId,
          loserId: sf2.participantB!.archerId,
        ),
      );
      expect(event.status, CompetitionStatus.ongoing);

      // Play Final r1_m0 (arc-1 vs winner of sf2)
      final finalMatch = event.bracketMatches.firstWhere((m) => m.id == 'r1_m0');
      event = applyMatchResult(
        event,
        finalMatch.copyWith(
          setPointsA: 6,
          setPointsB: 2,
          winnerId: finalMatch.participantA!.archerId,
          loserId: finalMatch.participantB!.archerId,
        ),
      );
      expect(event.status, CompetitionStatus.completed);

      final podium = computePodium(event);
      expect(podium.first?.archerId, 'arc-1');
      expect(podium.second?.archerId, 'arc-3');
      expect(podium.third?.archerId, 'arc-2');
    });

    test('CompetitionEvent JSON round-trip persists cleanly with zero Gmail PII', () {
      final event = _baseEvent(
        participants: _participantsFrom(_sampleArchers(2)),
      );
      final encoded = jsonEncode(event.toJson());
      expect(encoded.contains('@gmail.com'), isFalse);
      final decoded = CompetitionEvent.fromJson(
        jsonDecode(encoded) as Map<String, dynamic>,
      );
      expect(decoded.id, event.id);
      expect(decoded.name, event.name);
      expect(decoded.knockoutRule, KnockoutMatchRule.setSystem);
      expect(decoded.participants.length, 2);
      expect(decoded.participants.first.displayName, 'Ahmad Fauzan');
    });

    test('CompetitionEvent.fromJson supports 1–500 rounds/arrows and clamps out-of-range values', () {
      final baseJson = _baseEvent(
        roundCount: 500,
        arrowsPerRound: 500,
        participants: _participantsFrom(_sampleArchers(2)),
      ).toJson();
      final maxDecoded = CompetitionEvent.fromJson(baseJson);
      expect(maxDecoded.roundCount, 500);
      expect(maxDecoded.arrowsPerRound, 500);

      final lowJson = Map<String, dynamic>.from(baseJson)
        ..['roundCount'] = 0
        ..['arrowsPerRound'] = -5;
      final lowDecoded = CompetitionEvent.fromJson(lowJson);
      expect(lowDecoded.roundCount, 1);
      expect(lowDecoded.arrowsPerRound, 1);

      final highJson = Map<String, dynamic>.from(baseJson)
        ..['roundCount'] = 999
        ..['arrowsPerRound'] = 750;
      final highDecoded = CompetitionEvent.fromJson(highJson);
      expect(highDecoded.roundCount, 500);
      expect(highDecoded.arrowsPerRound, 500);
    });

    test('QualificationRoundScore summary entry round-trips JSON and updates computeStandings accurately', () {
      const summary = QualificationRoundScore(
        roundNumber: 1,
        values: <int>[],
        summaryHits: 85,
        summaryPoints: 720,
        arrowCountOverride: 100,
      );
      expect(summary.isSummaryEntry, isTrue);
      expect(summary.arrowCount, 100);
      expect(summary.hits, 85);
      expect(summary.points, 720);

      final decoded = QualificationRoundScore.fromJson(
        jsonDecode(jsonEncode(summary.toJson())) as Map<String, dynamic>,
      );
      expect(decoded.isSummaryEntry, isTrue);
      expect(decoded.values, isEmpty);
      expect(decoded.arrowCount, 100);
      expect(decoded.hits, 85);
      expect(decoded.points, 720);

      var event = _baseEvent(
        format: CompetitionFormat.cumulativeHitCount,
        scoringMode: CompetitionScoringMode.targetPoints,
        roundCount: 2,
        arrowsPerRound: 100,
        participants: _participantsFrom(_sampleArchers(2)),
      );
      event = saveQualificationRound(event, 'arc-1', decoded);
      event = saveQualificationRound(
        event,
        'arc-2',
        const QualificationRoundScore(
          roundNumber: 1,
          values: <int>[],
          summaryHits: 90,
          summaryPoints: 720,
          arrowCountOverride: 100,
        ),
      );

      final standings = computeStandings(event);
      expect(standings.map((s) => s.participant.archerId).toList(),
          <String>['arc-2', 'arc-1']);
      expect(standings.first.arrowsShot, 100);
      expect(standings.first.totalPoints, 720);
      expect(standings.first.totalHits, 90);
    });

    test('addCompetitionParticipants deduplicates, preserves bracket/scores, and ignores completed events', () {
      final allArchers = _sampleArchers(4);
      var event = _baseEvent(
        format: CompetitionFormat.qualificationKnockout,
        roundCount: 2,
        arrowsPerRound: 3,
        bracketSize: 4,
        participants: _participantsFrom(allArchers.take(2).toList()),
      );
      event = saveQualificationRound(
        event,
        'arc-1',
        const QualificationRoundScore(roundNumber: 1, values: <int>[1, 1, 0]),
      );
      final bracket = generateKnockoutBracket(event, computeStandings(event));
      event = event.copyWith(
        status: CompetitionStatus.ongoing,
        bracketMatches: bracket,
      );

      final additions = <CompetitionParticipant>[
        _participantsFrom(<ArcherProfile>[allArchers[1]]).single, // duplikat peserta lama
        _participantsFrom(<ArcherProfile>[allArchers[2]]).single,
        _participantsFrom(<ArcherProfile>[allArchers[2]]).single, // duplikat dalam additions
        _participantsFrom(<ArcherProfile>[allArchers[3]]).single,
      ];
      final updated = addCompetitionParticipants(event, additions);
      expect(updated.participants.map((p) => p.archerId).toList(),
          <String>['arc-1', 'arc-2', 'arc-3', 'arc-4']);
      expect(updated.qualificationScores['arc-1']?.single.hits, 2);
      expect(updated.bracketMatches.length, event.bracketMatches.length);
      expect(updated.status, CompetitionStatus.ongoing);

      // Event selesai tidak boleh ditambah peserta
      final finished = updated.copyWith(status: CompetitionStatus.completed);
      final afterFinished = addCompetitionParticipants(
        finished,
        <CompetitionParticipant>[
          const CompetitionParticipant(
            archerId: 'arc-late',
            displayName: 'Telat',
          ),
        ],
      );
      expect(afterFinished.participants.length, 4);
    });
  });

  group('Pertandingan widget tests', () {
    testWidgets('Drawer switches to Pertandingan, persists active module, and displays empty state', (
      WidgetTester tester,
    ) async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      tester.view.physicalSize = const Size(412 * 3, 915 * 3);
      tester.view.devicePixelRatio = 3;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(const KemanTrackerApp());
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('open_drawer_btn')));
      await tester.pumpAndSettle();

      expect(
        tester.getTopLeft(find.byKey(const Key('drawer_module_archery'))).dy,
        lessThan(
          tester
              .getTopLeft(find.byKey(const Key('drawer_module_competitions')))
              .dy,
        ),
      );

      await tester.tap(find.byKey(const Key('drawer_module_competitions')));
      await tester.pumpAndSettle();

      expect(find.text('Pertandingan · 0 acara'), findsOneWidget);
      expect(find.byKey(const Key('create_competition_fab')), findsOneWidget);
      expect(find.byKey(const Key('empty_create_comp_btn')), findsOneWidget);
      expect(find.byKey(const Key('comp_filter_all')), findsOneWidget);
      expect(find.byKey(const Key('nav_bar')), findsNothing);

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString(storageKeyActiveModule), 'competitions');
    });

    testWidgets('3-step wizard supports Sistem Set / Total Kumulatif, inline Pemanah Baru, and zero Gmail PII', (
      WidgetTester tester,
    ) async {
      final storage = StorageService();
      final archers = _sampleArchers(3);
      SharedPreferences.setMockInitialValues(<String, Object>{
        storageKeyActiveModule: 'competitions',
      });
      await storage.saveArchers(archers);

      tester.view.physicalSize = const Size(412 * 3, 915 * 3);
      tester.view.devicePixelRatio = 3;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(KemanTrackerApp(storageService: storage));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('create_competition_fab')));
      await tester.pumpAndSettle();

      // Step 1: Info Acara
      await tester.enterText(
        find.byKey(const Key('comp_name_field')),
        'Kejuaraan Keman 2027',
      );
      await tester.enterText(
        find.byKey(const Key('comp_location_field')),
        'Stadion Utama',
      );
      await tester.tap(find.byKey(const Key('wizard_next_btn')));
      await tester.pumpAndSettle();

      // Step 2: Format & Knockout winner rules
      await tester.tap(find.byKey(const Key('format_knockout_card')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('knockout_rule_set')), findsOneWidget);
      expect(
        find.byKey(const Key('knockout_rule_cumulative')),
        findsOneWidget,
      );
      await tester.ensureVisible(
        find.byKey(const Key('knockout_rule_cumulative')),
      );
      await tester.tap(find.byKey(const Key('knockout_rule_cumulative')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('knockout_rule_set')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('bracket_size_4')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('wizard_next_btn')));
      await tester.pumpAndSettle();

      // Step 3: Pilih Peserta (zero Gmail displayed)
      expect(find.textContaining('@gmail.com'), findsNothing);

      // Tambah pemanah ke-4 inline
      await tester.tap(find.byKey(const Key('wizard_add_archer_btn')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('archer_name_field')),
        'Dina Kusuma',
      );
      await tester.enterText(
        find.byKey(const Key('archer_gmail_field')),
        'dina.kusuma@gmail.com',
      );
      await tester.ensureVisible(find.byKey(const Key('save_archer_btn')));
      await tester.tap(find.byKey(const Key('save_archer_btn')));
      await tester.pumpAndSettle();

      expect(find.text('Dina Kusuma'), findsOneWidget);
      expect(find.textContaining('@gmail.com'), findsNothing);

      // Pilih 3 pemanah pertama (ke-4 Dina sudah otomatis terpilih atau pilih manual)
      for (final a in archers) {
        final tile = find.byKey(Key('wizard_pick_archer_${a.id}'));
        await tester.ensureVisible(tile);
        await tester.tap(tile);
        await tester.pumpAndSettle();
      }
      expect(find.textContaining('@gmail.com'), findsNothing);

      await tester.tap(find.byKey(const Key('wizard_submit_btn')));
      await tester.pumpAndSettle();

      // Masuk ke layar detail acara (muncul di AppBar & header detail)
      expect(find.text('Kejuaraan Keman 2027'), findsWidgets);
      expect(find.textContaining('@gmail.com'), findsNothing);

      final loadedComps = await storage.loadCompetitions();
      expect(loadedComps.length, 1);
      expect(loadedComps.first.participants.length, greaterThanOrEqualTo(3));
      expect(loadedComps.first.knockoutRule, KnockoutMatchRule.setSystem);
      final prefs = await SharedPreferences.getInstance();
      expect(
        (prefs.getString(storageKeyCompetitions) ?? '').contains('@gmail.com'),
        isFalse,
      );
    });

    testWidgets('Cumulative Hit/Miss scoring updates standings and shows podium when complete', (
      WidgetTester tester,
    ) async {
      final storage = StorageService();
      final event = _baseEvent(
        id: 'cmp-cum-01',
        format: CompetitionFormat.cumulativeHitCount,
        scoringMode: CompetitionScoringMode.hitMiss,
        roundCount: 1,
        arrowsPerRound: 3,
        participants: _participantsFrom(_sampleArchers(2)),
      );
      SharedPreferences.setMockInitialValues(<String, Object>{
        storageKeyActiveModule: 'competitions',
      });
      await storage.saveCompetitions(<CompetitionEvent>[event]);

      tester.view.physicalSize = const Size(412 * 3, 915 * 3);
      tester.view.devicePixelRatio = 3;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(KemanTrackerApp(storageService: storage));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('comp_card_cmp-cum-01')));
      await tester.pumpAndSettle();

      // Input skor untuk arc-1: 3 Hit
      await tester.tap(find.byKey(const Key('input_qual_score_arc-1')));
      await tester.pumpAndSettle();
      for (var i = 0; i < 3; i += 1) {
        await tester.tap(find.byKey(Key('round_hit_toggle_$i')));
        await tester.pump();
      }
      await tester.ensureVisible(find.byKey(const Key('round_score_save_btn')));
      await tester.tap(find.byKey(const Key('round_score_save_btn')));
      await tester.pumpAndSettle();

      // Input skor untuk arc-2: 1 Hit
      await tester.tap(find.byKey(const Key('input_qual_score_arc-2')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('round_hit_toggle_0')));
      await tester.pump();
      await tester.ensureVisible(find.byKey(const Key('round_score_save_btn')));
      await tester.tap(find.byKey(const Key('round_score_save_btn')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('competition_podium_card')), findsOneWidget);
      expect(find.text('Selesai'), findsWidgets);
    });

    testWidgets('Knockout Set System handles 5-5 shoot-off, Bronze match, Podium, and delete dialog', (
      WidgetTester tester,
    ) async {
      final storage = StorageService();
      var event = _baseEvent(
        id: 'cmp-ko-01',
        format: CompetitionFormat.qualificationKnockout,
        knockoutRule: KnockoutMatchRule.setSystem,
        roundCount: 1,
        arrowsPerRound: 3,
        bracketSize: 4,
        participants: _participantsFrom(_sampleArchers(4)),
      );
      event = event.copyWith(
        status: CompetitionStatus.ongoing,
        bracketMatches: generateKnockoutBracket(event, computeStandings(event)),
      );
      SharedPreferences.setMockInitialValues(<String, Object>{
        storageKeyActiveModule: 'competitions',
      });
      await storage.saveCompetitions(<CompetitionEvent>[event]);

      tester.view.physicalSize = const Size(412 * 3, 915 * 3);
      tester.view.devicePixelRatio = 3;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(KemanTrackerApp(storageService: storage));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('comp_card_cmp-ko-01')));
      await tester.pumpAndSettle();

      // Pindah ke tab Bagan Gugur
      await tester.tap(find.text('Bagan Gugur'));
      await tester.pumpAndSettle();

      // Semifinal 1 (r0_m0): 5-5 shoot-off -> pilih A menang
      final sf1Btn = find.byKey(const Key('score_match_r0_m0'));
      await tester.ensureVisible(sf1Btn);
      await tester.tap(sf1Btn);
      await tester.pumpAndSettle();

      const setScoresA = <String>['28', '25', '27', '28', '24'];
      const setScoresB = <String>['25', '28', '27', '26', '29'];
      for (var i = 0; i < 5; i += 1) {
        if (i >= 3) {
          final addBtn = find.byKey(const Key('add_set_row_btn'));
          if (addBtn.evaluate().isNotEmpty) {
            await tester.ensureVisible(addBtn);
            await tester.tap(addBtn);
            await tester.pumpAndSettle();
          }
        }
        final fieldA = find.byKey(Key('set_${i + 1}_a'));
        final fieldB = find.byKey(Key('set_${i + 1}_b'));
        await tester.ensureVisible(fieldA);
        await tester.enterText(fieldA, setScoresA[i]);
        await tester.enterText(fieldB, setScoresB[i]);
        await tester.pump();
      }
      final shootOffA = find.byKey(const Key('shootoff_pick_a'));
      await tester.ensureVisible(shootOffA);
      await tester.tap(shootOffA);
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byKey(const Key('save_match_result_btn')));
      await tester.tap(find.byKey(const Key('save_match_result_btn')));
      await tester.pumpAndSettle();

      // Semifinal 2 (r0_m1): 6-0 cepat untuk A
      final sf2Btn = find.byKey(const Key('score_match_r0_m1'));
      await tester.ensureVisible(sf2Btn);
      await tester.tap(sf2Btn);
      await tester.pumpAndSettle();
      for (var i = 0; i < 3; i += 1) {
        await tester.enterText(find.byKey(Key('set_${i + 1}_a')), '29');
        await tester.enterText(find.byKey(Key('set_${i + 1}_b')), '20');
        await tester.pump();
      }
      await tester.ensureVisible(find.byKey(const Key('save_match_result_btn')));
      await tester.tap(find.byKey(const Key('save_match_result_btn')));
      await tester.pumpAndSettle();

      // Pindah ke tab Final
      await tester.tap(find.byKey(const Key('bracket_round_tab_1')));
      await tester.pumpAndSettle();

      // Final (r1_m0)
      await tester.ensureVisible(find.byKey(const Key('score_match_r1_m0')));
      await tester.tap(find.byKey(const Key('score_match_r1_m0')));
      await tester.pumpAndSettle();
      for (var i = 0; i < 3; i += 1) {
        await tester.enterText(find.byKey(Key('set_${i + 1}_a')), '28');
        await tester.enterText(find.byKey(Key('set_${i + 1}_b')), '22');
        await tester.pump();
      }
      await tester.ensureVisible(find.byKey(const Key('save_match_result_btn')));
      await tester.tap(find.byKey(const Key('save_match_result_btn')));
      await tester.pumpAndSettle();

      // Bronze (bronze)
      await tester.ensureVisible(find.byKey(const Key('score_match_bronze')));
      await tester.tap(find.byKey(const Key('score_match_bronze')));
      await tester.pumpAndSettle();
      for (var i = 0; i < 3; i += 1) {
        await tester.enterText(find.byKey(Key('set_${i + 1}_a')), '27');
        await tester.enterText(find.byKey(Key('set_${i + 1}_b')), '24');
        await tester.pump();
      }
      await tester.ensureVisible(find.byKey(const Key('save_match_result_btn')));
      await tester.tap(find.byKey(const Key('save_match_result_btn')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('competition_podium_card')), findsOneWidget);

      // Uji dialog hapus (harus menunggu konfirmasi sebelum pop)
      await tester.tap(find.byTooltip('Hapus Pertandingan'));
      await tester.pumpAndSettle();
      expect(find.text('Hapus Pertandingan?'), findsOneWidget);
      await tester.tap(find.byKey(const Key('confirm_delete_comp_btn')));
      await tester.pumpAndSettle();

      expect(await storage.loadCompetitions(), isEmpty);
    });

    testWidgets('DeX 1280x800 Light mode displays NavigationRail Pertandingan and side-by-side layout without overflow', (
      WidgetTester tester,
    ) async {
      final storage = StorageService();
      var event = _baseEvent(
        id: 'cmp-dex-01',
        format: CompetitionFormat.qualificationKnockout,
        bracketSize: 4,
        participants: _participantsFrom(_sampleArchers(4)),
      );
      event = event.copyWith(
        status: CompetitionStatus.ongoing,
        bracketMatches: generateKnockoutBracket(event, computeStandings(event)),
      );
      SharedPreferences.setMockInitialValues(<String, Object>{
        storageKeyActiveModule: 'competitions',
      });
      await storage.saveCompetitions(<CompetitionEvent>[event]);

      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        KemanTrackerApp(
          storageService: storage,
          initialThemeMode: ThemeMode.light,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('nav_rail')), findsOneWidget);
      expect(find.byKey(const Key('dex_create_comp_btn')), findsOneWidget);
      expect(find.text('Keman Tracker · Pertandingan (1)'), findsOneWidget);
      expect(find.byKey(const Key('match_card_r0_m0')), findsOneWidget);
      expect(find.byKey(const Key('match_card_r1_m0')), findsOneWidget);
      expect(find.byKey(const Key('match_card_bronze')), findsOneWidget);
      expect(find.textContaining('@gmail.com'), findsNothing);
    });

    testWidgets('Knockout Total Kumulatif generates bracket, resolves tied shoot-off, and propagates winner', (
      WidgetTester tester,
    ) async {
      final storage = StorageService();
      final event = _baseEvent(
        id: 'cmp-ko-cum-01',
        format: CompetitionFormat.qualificationKnockout,
        knockoutRule: KnockoutMatchRule.singleRoundCumulative,
        roundCount: 1,
        arrowsPerRound: 3,
        bracketSize: 4,
        participants: _participantsFrom(_sampleArchers(4)),
      );
      SharedPreferences.setMockInitialValues(<String, Object>{
        storageKeyActiveModule: 'competitions',
      });
      await storage.saveCompetitions(<CompetitionEvent>[event]);

      tester.view.physicalSize = const Size(412 * 3, 915 * 3);
      tester.view.devicePixelRatio = 3;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(KemanTrackerApp(storageService: storage));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('comp_card_cmp-ko-cum-01')));
      await tester.pumpAndSettle();

      final genBtn = find.byKey(const Key('generate_bracket_btn'));
      await tester.ensureVisible(genBtn);
      await tester.tap(genBtn);
      await tester.pumpAndSettle();

      // Otomatis berpindah ke Bagan Gugur
      final sf1Btn = find.byKey(const Key('score_match_r0_m0'));
      await tester.ensureVisible(sf1Btn);
      await tester.tap(sf1Btn);
      await tester.pumpAndSettle();

      await tester.enterText(find.byKey(const Key('cum_match_a')), '25');
      await tester.enterText(find.byKey(const Key('cum_match_b')), '25');
      await tester.pump();

      final shootOffB = find.byKey(const Key('shootoff_pick_b'));
      await tester.ensureVisible(shootOffB);
      await tester.tap(shootOffB);
      await tester.pumpAndSettle();

      final saveBtn = find.byKey(const Key('save_match_result_btn'));
      await tester.ensureVisible(saveBtn);
      await tester.tap(saveBtn);
      await tester.pumpAndSettle();

      final updatedList = await storage.loadCompetitions();
      final sf1 = updatedList.first.bracketMatches
          .firstWhere((m) => m.id == 'r0_m0');
      final finalMatch = updatedList.first.bracketMatches
          .firstWhere((m) => m.id == 'r1_m0');
      expect(sf1.isCompleted, isTrue);
      expect(sf1.winnerId, sf1.participantB!.archerId);
      expect(sf1.shootOffWinnerId, sf1.participantB!.archerId);
      expect(finalMatch.participantA?.archerId, sf1.participantB!.archerId);
    });

    testWidgets('Wizard Step 2 validates 1–500 bounds and accepts free values, steppers, and presets', (
      WidgetTester tester,
    ) async {
      final storage = StorageService();
      final archers = _sampleArchers(2);
      SharedPreferences.setMockInitialValues(<String, Object>{
        storageKeyActiveModule: 'competitions',
      });
      await storage.saveArchers(archers);

      tester.view.physicalSize = const Size(412 * 3, 915 * 3);
      tester.view.devicePixelRatio = 3;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(KemanTrackerApp(storageService: storage));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('create_competition_fab')));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const Key('comp_name_field')),
        'Maraton 500 Panah',
      );
      await tester.enterText(
        find.byKey(const Key('comp_location_field')),
        'Lapangan Terbuka',
      );
      await tester.tap(find.byKey(const Key('wizard_next_btn')));
      await tester.pumpAndSettle();

      final roundField = find.byKey(const Key('comp_round_count_field'));
      final arrowsField = find.byKey(const Key('comp_arrows_per_round_field'));
      final nextBtn = find.byKey(const Key('wizard_next_btn'));

      // Kosong harus diblokir saat klik Lanjut
      await tester.ensureVisible(roundField);
      await tester.enterText(roundField, '');
      await tester.pumpAndSettle();
      await tester.tap(nextBtn);
      await tester.pumpAndSettle();
      expect(find.text('Masukkan angka 1–500.'), findsOneWidget);

      // 0 dan 501 harus ditolak
      await tester.enterText(roundField, '0');
      await tester.enterText(arrowsField, '501');
      await tester.pumpAndSettle();
      await tester.tap(nextBtn);
      await tester.pumpAndSettle();
      expect(find.text('Masukkan angka 1–500.'), findsNWidgets(2));

      // Preset dan stepper berfungsi
      await tester.ensureVisible(find.byKey(const Key('comp_round_preset_10')));
      await tester.tap(find.byKey(const Key('comp_round_preset_10')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('comp_round_inc_btn')));
      await tester.pumpAndSettle();
      expect(
        tester.widget<TextField>(roundField).controller?.text,
        '11',
      );
      await tester.tap(find.byKey(const Key('comp_round_dec_btn')));
      await tester.pumpAndSettle();
      expect(
        tester.widget<TextField>(roundField).controller?.text,
        '10',
      );

      // Input bebas 150 × 250 -> ringkasan total & lanjut
      await tester.enterText(roundField, '150');
      await tester.enterText(arrowsField, '250');
      await tester.pumpAndSettle();
      expect(
        find.text('Rentang 1–500 · Total: 37500 panah / peserta'),
        findsOneWidget,
      );

      // Batas maksimum 500 × 500 -> lolos ke Langkah 3
      await tester.enterText(roundField, '500');
      await tester.enterText(arrowsField, '500');
      await tester.pumpAndSettle();
      expect(
        find.text('Rentang 1–500 · Total: 250000 panah / peserta'),
        findsOneWidget,
      );

      await tester.tap(nextBtn);
      await tester.pumpAndSettle();

      for (final a in archers) {
        final tile = find.byKey(Key('wizard_pick_archer_${a.id}'));
        await tester.ensureVisible(tile);
        await tester.tap(tile);
        await tester.pumpAndSettle();
      }
      await tester.tap(find.byKey(const Key('wizard_submit_btn')));
      await tester.pumpAndSettle();

      final saved = await storage.loadCompetitions();
      expect(saved.single.roundCount, 500);
      expect(saved.single.arrowsPerRound, 500);
      expect(find.textContaining('500 rambahan × 500 panah'), findsOneWidget);
    });

    testWidgets('High-volume 100x100 score sheet supports jump stepper, Total Langsung default, and paginated Per-Panah on mobile and DeX', (
      WidgetTester tester,
    ) async {
      final storage = StorageService();
      final ptsEvent = _baseEvent(
        id: 'cmp-big-pts',
        format: CompetitionFormat.cumulativeHitCount,
        scoringMode: CompetitionScoringMode.targetPoints,
        roundCount: 100,
        arrowsPerRound: 100,
        participants: _participantsFrom(_sampleArchers(2)),
      );
      final hitEvent = _baseEvent(
        id: 'cmp-big-hit',
        format: CompetitionFormat.cumulativeHitCount,
        scoringMode: CompetitionScoringMode.hitMiss,
        roundCount: 50,
        arrowsPerRound: 50,
        participants: _participantsFrom(_sampleArchers(2)),
      );
      SharedPreferences.setMockInitialValues(<String, Object>{
        storageKeyActiveModule: 'competitions',
      });
      await storage.saveCompetitions(<CompetitionEvent>[ptsEvent, hitEvent]);

      tester.view.physicalSize = const Size(412 * 3, 915 * 3);
      tester.view.devicePixelRatio = 3;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(KemanTrackerApp(storageService: storage));
      await tester.pumpAndSettle();

      // Uji Poin Target 100x100
      await tester.tap(find.byKey(const Key('comp_card_cmp-big-pts')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('input_qual_score_arc-1')));
      await tester.pumpAndSettle();

      // Otomatis pakai stepper lompat rambahan & mode Total Langsung
      expect(find.byKey(const Key('round_jump_field')), findsOneWidget);
      expect(find.byKey(const Key('round_summary_points_field')), findsOneWidget);

      await tester.tap(find.byKey(const Key('round_next_btn')));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<TextField>(find.byKey(const Key('round_jump_field')))
            .controller
            ?.text,
        '2',
      );
      await tester.enterText(find.byKey(const Key('round_jump_field')), '10');
      await tester.pumpAndSettle();
      expect(find.text('Simpan Rambahan 10'), findsOneWidget);

      // Uji validasi konsistensi Jumlah Kena
      await tester.enterText(
        find.byKey(const Key('round_summary_points_field')),
        '720',
      );
      await tester.enterText(
        find.byKey(const Key('round_summary_hits_field')),
        '10',
      );
      await tester.ensureVisible(find.byKey(const Key('round_score_save_btn')));
      await tester.tap(find.byKey(const Key('round_score_save_btn')));
      await tester.pumpAndSettle();
      expect(find.textContaining('tidak konsisten'), findsOneWidget);

      // Simpan dengan hits valid (85 kena, 720 poin)
      await tester.enterText(
        find.byKey(const Key('round_summary_hits_field')),
        '85',
      );
      await tester.tap(find.byKey(const Key('round_score_save_btn')));
      await tester.pumpAndSettle();

      var updated = (await storage.loadCompetitions())
          .firstWhere((e) => e.id == 'cmp-big-pts');
      final savedRound = updated.qualificationScores['arc-1']!.single;
      expect(savedRound.roundNumber, 10);
      expect(savedRound.isSummaryEntry, isTrue);
      expect(savedRound.values, isEmpty);
      expect(savedRound.points, 720);
      expect(savedRound.hits, 85);
      expect(savedRound.arrowCount, 100);
      expect(computeStandings(updated).first.arrowsShot, 100);

      // Buka ulang -> switch ke Per-Panah berhalaman (24 panah/halaman)
      await tester.tap(find.byKey(const Key('input_qual_score_arc-2')));
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(
          of: find.byKey(const Key('round_input_mode_segmented')),
          matching: find.text('Per-Panah'),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('Panah 1–24 / 100'), findsOneWidget);
      await tester.tap(find.byKey(const Key('arrow_page_next_btn')));
      await tester.pumpAndSettle();
      expect(find.textContaining('Panah 25–48 / 100'), findsOneWidget);
      await tester.tap(find.byTooltip('Tutup'));
      await tester.pumpAndSettle();

      // Kembali & uji Hit/Miss 50x50
      await tester.pageBack();
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('comp_card_cmp-big-hit')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('input_qual_score_arc-1')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('round_summary_hits_field')),
        '42',
      );
      await tester.ensureVisible(find.byKey(const Key('round_score_save_btn')));
      await tester.tap(find.byKey(const Key('round_score_save_btn')));
      await tester.pumpAndSettle();

      updated = (await storage.loadCompetitions())
          .firstWhere((e) => e.id == 'cmp-big-hit');
      expect(updated.qualificationScores['arc-1']!.single.hits, 42);
      expect(updated.qualificationScores['arc-1']!.single.arrowCount, 50);

      // Cek Samsung DeX 1280x800 Light mode bebas overflow
      await tester.pumpWidget(const SizedBox.shrink());
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1;
      await tester.pumpWidget(
        KemanTrackerApp(
          storageService: storage,
          initialThemeMode: ThemeMode.light,
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('input_qual_score_arc-1')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('round_jump_field')), findsOneWidget);
      expect(find.byKey(const Key('round_summary_points_field')), findsOneWidget);
    });

    testWidgets('Adds existing and inline Pemanah during active Pertandingan (mobile & DeX) and hides button when completed', (
      WidgetTester tester,
    ) async {
      final storage = StorageService();
      final archers = _sampleArchers(4);
      var ongoingEvent = _baseEvent(
        id: 'cmp-add-part-01',
        format: CompetitionFormat.qualificationKnockout,
        roundCount: 1,
        arrowsPerRound: 3,
        bracketSize: 4,
        participants: _participantsFrom(archers.take(2).toList()),
      );
      ongoingEvent = ongoingEvent.copyWith(
        status: CompetitionStatus.ongoing,
        bracketMatches:
            generateKnockoutBracket(ongoingEvent, computeStandings(ongoingEvent)),
      );
      final doneEvent = _baseEvent(
        id: 'cmp-done-01',
        format: CompetitionFormat.cumulativeHitCount,
        roundCount: 1,
        arrowsPerRound: 3,
        participants: _participantsFrom(archers.take(2).toList()),
      ).copyWith(status: CompetitionStatus.completed);

      SharedPreferences.setMockInitialValues(<String, Object>{
        storageKeyActiveModule: 'competitions',
      });
      await storage.saveArchers(archers);
      await storage.saveCompetitions(<CompetitionEvent>[ongoingEvent, doneEvent]);

      tester.view.physicalSize = const Size(412 * 3, 915 * 3);
      tester.view.devicePixelRatio = 3;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(KemanTrackerApp(storageService: storage));
      await tester.pumpAndSettle();

      // Buka acara berlangsung -> tab Peserta
      await tester.tap(find.byKey(const Key('comp_card_cmp-add-part-01')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Peserta'));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('detail_add_participants_btn')), findsOneWidget);
      expect(find.byKey(const Key('bracket_outdated_notice')), findsOneWidget);

      await tester.tap(find.byKey(const Key('detail_add_participants_btn')));
      await tester.pumpAndSettle();

      // Peserta lama (arc-1, arc-2) tidak muncul & nol Gmail tampil
      expect(find.byKey(const Key('add_part_pick_arc-1')), findsNothing);
      expect(find.byKey(const Key('add_part_pick_arc-2')), findsNothing);
      expect(find.byKey(const Key('add_part_pick_arc-3')), findsOneWidget);
      expect(find.textContaining('@gmail.com'), findsNothing);

      // Pilih arc-3 & buat pemanah baru inline "Zaki Pratama"
      await tester.tap(find.byKey(const Key('add_part_pick_arc-3')));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('add_part_new_archer_btn')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('archer_name_field')),
        'Zaki Pratama',
      );
      await tester.enterText(
        find.byKey(const Key('archer_gmail_field')),
        'zaki.pratama@gmail.com',
      );
      await tester.ensureVisible(find.byKey(const Key('save_archer_btn')));
      await tester.tap(find.byKey(const Key('save_archer_btn')));
      await tester.pumpAndSettle();

      expect(find.text('Zaki Pratama'), findsOneWidget);
      expect(find.textContaining('@gmail.com'), findsNothing);

      await tester.tap(find.byKey(const Key('add_part_confirm_btn')));
      await tester.pumpAndSettle();

      expect(find.text('Daftar Peserta (4)'), findsOneWidget);
      expect(find.text('Zaki Pratama'), findsOneWidget);
      expect(find.textContaining('@gmail.com'), findsNothing);

      // Pindah ke tab Kualifikasi -> peserta baru siap diinput skor
      await tester.tap(find.text('Kualifikasi'));
      await tester.pumpAndSettle();
      expect(find.text('Zaki Pratama'), findsOneWidget);
      expect(find.textContaining('0/1 rambahan'), findsWidgets);

      final savedComps = await storage.loadCompetitions();
      final savedOngoing =
          savedComps.firstWhere((c) => c.id == 'cmp-add-part-01');
      expect(savedOngoing.participants.length, 4);
      expect(savedOngoing.bracketMatches.length, ongoingEvent.bracketMatches.length);
      final prefs = await SharedPreferences.getInstance();
      expect(
        (prefs.getString(storageKeyCompetitions) ?? '').contains('@gmail.com'),
        isFalse,
      );

      // Acara selesai -> tombol Tambah Peserta tidak tampil
      await tester.pageBack();
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('comp_card_cmp-done-01')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Peserta'));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('detail_add_participants_btn')), findsNothing);

      // Cek Samsung DeX 1280x800 Light mode bebas overflow
      await tester.pumpWidget(const SizedBox.shrink());
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1;
      await tester.pumpWidget(
        KemanTrackerApp(
          storageService: storage,
          initialThemeMode: ThemeMode.light,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Daftar Peserta (4)'), findsOneWidget);
      expect(find.byKey(const Key('detail_add_participants_btn')), findsOneWidget);
      expect(find.textContaining('@gmail.com'), findsNothing);
    });
  });
}
