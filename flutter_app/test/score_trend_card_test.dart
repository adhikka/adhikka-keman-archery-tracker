import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tracker/models/archery_session.dart';
import 'package:tracker/theme/keman_theme.dart';
import 'package:tracker/widgets/score_trend_card.dart';

ArcherySession _session({
  required String id,
  required String dateWib,
  required double totalScore,
  int arrowCount = 12,
  double distanceM = 18,
  String? createdAt,
}) {
  return ArcherySession(
    id: id,
    dateWib: dateWib,
    bow: defaultBow,
    drawLength: defaultDrawLength,
    technique: defaultTechnique,
    distanceM: distanceM,
    arrowCount: arrowCount,
    totalScore: totalScore,
    createdAt: createdAt ?? '${dateWib}T08:00:00+07:00',
  );
}

void main() {
  test('computeWindowStartDateWib returns 7-day inclusive start date in UTC-safe ISO format', () {
    expect(computeWindowStartDateWib('2026-12-22'), equals('2026-12-16'));
    expect(computeWindowStartDateWib('2026-01-03'), equals('2025-12-28'));
  });

  test('buildTrendPoints filters to 7-day window ending on selectedDateWib and sorts chronologically', () {
    final entries = <ArcherySession>[
      _session(id: 'old', dateWib: '2026-12-15', totalScore: 99),
      _session(id: 'day2', dateWib: '2026-12-21', totalScore: 198, arrowCount: 24),
      _session(id: 'future', dateWib: '2026-12-23', totalScore: 300),
      _session(
        id: 'day3a',
        dateWib: '2026-12-22',
        totalScore: 120,
        createdAt: '2026-12-22T07:00:00+07:00',
      ),
      _session(
        id: 'day3b',
        dateWib: '2026-12-22',
        totalScore: 214,
        arrowCount: 30,
        distanceM: 25,
        createdAt: '2026-12-22T09:00:00+07:00',
      ),
      _session(id: 'day1', dateWib: '2026-12-16', totalScore: 142, arrowCount: 18, distanceM: 10),
    ];

    final points = buildTrendPoints(entries, selectedDateWib: '2026-12-22');
    expect(points.map((p) => p.entryId).toList(), equals(<String>['day1', 'day2', 'day3a', 'day3b']));
    expect(points.map((p) => p.label).toList(), equals(<String>['12-16', '12-21', '12-22 #1', '12-22 #2']));
  });

  test('buildTrendPoints handles empty and single-point cases safely', () {
    expect(buildTrendPoints(const <ArcherySession>[], selectedDateWib: '2026-12-22'), isEmpty);

    final single = buildTrendPoints(
      <ArcherySession>[_session(id: 'solo', dateWib: '2026-12-22', totalScore: 84)],
      selectedDateWib: '2026-12-22',
    );
    expect(single.length, equals(1));
    expect(single.first.label, equals('12-22'));
    expect(computeTrendYAxisMax(single), greaterThan(84));
  });

  testWidgets('ScoreTrendCard renders exact Bahasa label, single Pilih Tanggal button, and readout without overflow', (
    WidgetTester tester,
  ) async {
    var pickerCalls = 0;
    final entries = <ArcherySession>[
      _session(id: 's1', dateWib: '2026-12-20', totalScore: 142, arrowCount: 18, distanceM: 10),
      _session(id: 's2', dateWib: '2026-12-21', totalScore: 198, arrowCount: 24, distanceM: 18),
      _session(id: 's3', dateWib: '2026-12-22', totalScore: 214, arrowCount: 30, distanceM: 25),
    ];

    tester.view.physicalSize = const Size(412 * 3, 915 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(
      MaterialApp(
        theme: buildKemanTheme(),
        home: Scaffold(
          body: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: ScoreTrendCard(
              entries: entries,
              selectedDateWib: '2026-12-22',
              onPickDate: () => pickerCalls += 1,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Grafik Tren Latihan'), findsOneWidget);
    expect(find.text('Pilih Tanggal'), findsOneWidget);
    expect(find.text('Total skor · 2026-12-16 s.d. 2026-12-22'), findsOneWidget);
    expect(find.text('214 pts'), findsOneWidget);
    expect(find.text('30 panah · 25 m'), findsOneWidget);

    await tester.tap(find.text('Pilih Tanggal'));
    expect(pickerCalls, equals(1));
  });

  testWidgets('ScoreTrendCard renders clean empty state when no sessions fall in range', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: buildKemanTheme(),
        home: Scaffold(
          body: ScoreTrendCard(
            entries: const <ArcherySession>[],
            selectedDateWib: '2026-12-22',
            onPickDate: () {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Grafik Tren Latihan'), findsOneWidget);
    expect(find.text('Belum ada data tren pada rentang ini'), findsOneWidget);
  });
}
