import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tracker/main.dart';
import 'package:tracker/models/archery_session.dart';
import 'package:tracker/models/daily_history_group.dart';
import 'package:tracker/services/storage_service.dart';

ArcherySession _makeSession({
  required String id,
  required String dateWib,
  required String createdAt,
  String bow = defaultBow,
  String drawLength = defaultDrawLength,
  String technique = defaultTechnique,
  double distanceM = 18,
  required List<int> scores,
  String notes = '',
}) {
  final total = scores.fold<int>(0, (sum, s) => sum + s).toDouble();
  return ArcherySession(
    id: id,
    dateWib: dateWib,
    bow: bow,
    drawLength: drawLength,
    technique: technique,
    distanceM: distanceM,
    arrowCount: scores.length,
    totalScore: total,
    arrowScores: scores,
    notes: notes,
    createdAt: createdAt,
  );
}

void main() {
  group('DailyHistoryGroup unit tests', () {
    test('formats Indonesian weekday, month, timeline rail parts, and WIB clock', () {
      expect(formatIndonesianDateWib('2026-12-31'), equals('Kam, 31 Des 2026'));
      expect(formatIndonesianDateWib('2026-12-30'), equals('Rab, 30 Des 2026'));
      expect(formatIndonesianDateWib('invalid'), equals('invalid'));

      final parts = extractTimelineRailParts('2026-12-31');
      expect(parts.day, equals('31'));
      expect(parts.month, equals('Des'));

      // 01:42 UTC = 08:42 WIB
      expect(formatSessionClockWib('2026-12-31T01:42:00Z'), equals('08:42'));
      expect(formatSessionClockWib('2026-12-31'), isNull);
    });

    test('groups newest-date-first, numbers #1..#N chronologically newest-on-top, and detects mixed setups', () {
      final entries = <ArcherySession>[
        _makeSession(
          id: 'd1-s1',
          dateWib: '2026-12-30',
          createdAt: '2026-12-30T01:00:00Z',
          scores: <int>[8, 8, 8, 8, 8, 8], // 48
        ),
        _makeSession(
          id: 'd2-s1',
          dateWib: '2026-12-31',
          createdAt: '2026-12-31T00:30:00Z',
          distanceM: 18,
          scores: <int>[8, 8, 9, 7, 8, 7], // 47
        ),
        _makeSession(
          id: 'd2-s2',
          dateWib: '2026-12-31',
          createdAt: '2026-12-31T01:15:00Z',
          distanceM: 25,
          bow: 'Korean Horn Bow',
          scores: <int>[8, 9, 8, 8, 8, 8], // 49
        ),
        _makeSession(
          id: 'd2-s3',
          dateWib: '2026-12-31',
          createdAt: '2026-12-31T01:42:00Z',
          distanceM: 18,
          scores: <int>[9, 10, 8, 9, 8, 8], // 52
        ),
      ];

      final groups = groupSessionsByDay(entries);
      expect(groups.length, equals(2));

      final latest = groups.first;
      expect(latest.dateWib, equals('2026-12-31'));
      expect(latest.sessionCount, equals(3));
      expect(latest.totalArrows, equals(18));
      expect(latest.totalScore, equals(148));
      expect(latest.averagePerSession, closeTo(49.333, 0.01));
      expect(latest.averagePerArrow, closeTo(8.222, 0.01));

      expect(latest.primaryBow, equals(defaultBow));
      expect(latest.bowSummary, equals('$defaultBow (+1 lainnya)'));
      expect(latest.primaryDistanceLabel, equals('18 m'));
      expect(latest.distanceSummary, equals('18 m, 25 m'));

      // Ditampilkan terbaru di atas (#3 -> #2 -> #1)
      expect(
        latest.sessions.map((s) => s.sequenceNumber).toList(),
        equals(<int>[3, 2, 1]),
      );
      expect(latest.sessions[0].wibClock, equals('08:42'));
      expect(latest.sessions[0].overridePills, isEmpty);
      expect(
        latest.sessions[1].overridePills,
        equals(<String>['25 m', 'Korean Horn Bow']),
      );
      expect(latest.sessions[2].overridePills, isEmpty);

      expect(groups[1].dateWib, equals('2026-12-30'));
      expect(groups[1].sessionCount, equals(1));
      expect(groups[1].totalScore, equals(48));
    });
  });

  group('Option 3 vertical date timeline widget tests', () {
    Future<StorageService> seedTwoDays() async {
      final today = getTodayWib();
      final yesterday = getDateDaysAgoWib(1);
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final storage = StorageService();
      await storage.saveEntries(<ArcherySession>[
        _makeSession(
          id: 'today-s2',
          dateWib: today,
          createdAt: '${today}T01:42:00Z',
          distanceM: 18,
          scores: <int>[9, 10, 8, 9, 8, 8], // 52 -> 8,67 / panah
          notes: 'Rilis stabil',
        ),
        _makeSession(
          id: 'today-s1',
          dateWib: today,
          createdAt: '${today}T01:15:00Z',
          distanceM: 25,
          scores: <int>[8, 9, 8, 8, 8, 8], // 49 -> 8,17 / panah
        ),
        _makeSession(
          id: 'yesterday-s1',
          dateWib: yesterday,
          createdAt: '${yesterday}T02:00:00Z',
          distanceM: 18,
          scores: <int>[8, 8, 9, 9, 8, 8], // 50 -> 8,33 / panah
        ),
      ]);
      return storage;
    }

    testWidgets('newest day expanded, older collapsed, per-session avg visible, collapse-all works', (
      WidgetTester tester,
    ) async {
      final today = getTodayWib();
      final yesterday = getDateDaysAgoWib(1);
      final storage = await seedTwoDays();

      tester.view.physicalSize = const Size(412 * 3, 915 * 3);
      tester.view.devicePixelRatio = 3;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(KemanTrackerApp(storageService: storage));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('nav_bar_riwayat')));
      await tester.pumpAndSettle();

      // Hari terbaru terbuka, hari lama terlipat
      expect(find.byKey(const Key('session_detail_today-s2')), findsOneWidget);
      expect(find.byKey(const Key('session_detail_today-s1')), findsOneWidget);
      expect(find.byKey(const Key('session_detail_yesterday-s1')), findsNothing);

      // Rata-rata per panah tampil pada setiap kartu detail sesi + pill pembeda 25 m
      expect(find.text('Rata-rata: 8,67 / panah'), findsOneWidget);
      expect(find.text('Rata-rata: 8,17 / panah'), findsOneWidget);
      expect(find.text('25 m'), findsOneWidget);
      expect(find.textContaining('18 m, 25 m'), findsOneWidget);

      // Buka hari kemarin secara manual
      final toggleYesterday = find.byKey(Key('toggle_date_$yesterday'));
      await tester.ensureVisible(toggleYesterday);
      await tester.tap(toggleYesterday);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('session_detail_yesterday-s1')), findsOneWidget);
      expect(find.text('Rata-rata: 8,33 / panah'), findsOneWidget);

      // Lipat Semua & Buka Semua
      await tester.ensureVisible(find.byKey(const Key('toggle_collapse_all_btn')));
      await tester.tap(find.byKey(const Key('toggle_collapse_all_btn')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('session_detail_today-s2')), findsNothing);
      expect(find.byKey(const Key('session_detail_yesterday-s1')), findsNothing);
      expect(find.text('Buka Semua'), findsOneWidget);

      await tester.tap(find.byKey(const Key('toggle_collapse_all_btn')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('session_detail_today-s2')), findsOneWidget);
      expect(find.byKey(Key('timeline_group_$today')), findsOneWidget);
    });

    testWidgets('hide date with Undo, persist hidden dates & left rail toggle, KPI stays intact, auto-unhide on save', (
      WidgetTester tester,
    ) async {
      final today = getTodayWib();
      final yesterday = getDateDaysAgoWib(1);
      final storage = await seedTwoDays();

      tester.view.physicalSize = const Size(412 * 3, 915 * 3);
      tester.view.devicePixelRatio = 3;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(KemanTrackerApp(storageService: storage));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('nav_bar_riwayat')));
      await tester.pumpAndSettle();

      // Total skor KPI strip = 52 + 49 + 50 = 151
      expect(find.text('151'), findsOneWidget);

      // Sembunyikan hari ini -> tetap terhitung di KPI strip, muncul Urungkan
      await tester.tap(find.byKey(Key('hide_date_$today')));
      await tester.pumpAndSettle();
      expect(find.byKey(Key('timeline_group_$today')), findsNothing);
      expect(find.text('151'), findsOneWidget);
      expect(find.text('1 tanggal disembunyikan · Kelola'), findsOneWidget);

      // Ketuk Urungkan untuk mengembalikan
      await tester.tap(find.text('Urungkan'));
      await tester.pumpAndSettle();
      expect(find.byKey(Key('timeline_group_$today')), findsOneWidget);

      // Sembunyikan kedua tanggal -> empty state 'Tampilkan Semua Tanggal'
      await tester.tap(find.byKey(Key('hide_date_$today')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(Key('hide_date_$yesterday')));
      await tester.pumpAndSettle();
      expect(
        find.text('Semua tanggal pada filter ini disembunyikan'),
        findsOneWidget,
      );

      final prefs = await SharedPreferences.getInstance();
      expect(
        prefs.getStringList(storageKeyHiddenDates),
        equals(<String>[yesterday, today]..sort()),
      );

      // Buka Kelola Tampilan Tanggal -> sembunyikan kolom tanggal kiri & pulihkan semua
      await tester.tap(find.byKey(const Key('hidden_dates_chip')));
      await tester.pumpAndSettle();
      expect(find.text('Kelola Tampilan Tanggal'), findsOneWidget);

      await tester.tap(find.byKey(const Key('toggle_timeline_rail_switch')));
      await tester.pumpAndSettle();
      expect(prefs.getBool(storageKeyHideTimelineRail), isTrue);

      await tester.tap(find.byKey(const Key('unhide_all_dates_btn')));
      await tester.pumpAndSettle();
      expect(find.byKey(Key('timeline_group_$today')), findsOneWidget);
      expect(find.byKey(Key('timeline_rail_node_$today')), findsNothing);

      // Sembunyikan lagi hari ini lalu simpan sesi baru hari ini -> auto-unhide
      await tester.tap(find.byKey(Key('hide_date_$today')));
      await tester.pumpAndSettle();
      expect(find.byKey(Key('timeline_group_$today')), findsNothing);

      await tester.tap(find.byKey(const Key('nav_bar_catat')));
      await tester.pumpAndSettle();
      final q9 = find.byKey(const Key('quick_score_9'));
      await tester.ensureVisible(q9);
      for (var i = 0; i < 6; i += 1) {
        await tester.tap(q9);
        await tester.pump();
      }
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Simpan Sesi'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Simpan Sesi'));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('nav_bar_riwayat')));
      await tester.pumpAndSettle();
      expect(find.byKey(Key('timeline_group_$today')), findsOneWidget);
    });

    testWidgets('renders cleanly in Light mode on Galaxy S26+ and Samsung DeX 1280x800', (
      WidgetTester tester,
    ) async {
      final storage = await seedTwoDays();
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

      final railRiwayat = find.descendant(
        of: find.byKey(const Key('nav_rail')),
        matching: find.text('Riwayat'),
      );
      await tester.tap(railRiwayat);
      await tester.pumpAndSettle();

      expect(find.text('Rata-rata: 8,67 / panah'), findsOneWidget);
      final historyTopLeft = tester.getTopLeft(find.text('Riwayat Latihan'));
      final trendTopLeft = tester.getTopLeft(find.text('Grafik Tren Latihan'));
      expect(trendTopLeft.dx, greaterThan(historyTopLeft.dx));
    });
  });
}
