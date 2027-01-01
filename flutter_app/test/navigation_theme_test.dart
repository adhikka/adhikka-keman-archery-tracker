import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tracker/main.dart';
import 'package:tracker/models/app_navigation.dart';
import 'package:tracker/models/archery_session.dart';
import 'package:tracker/services/storage_service.dart';

void main() {
  testWidgets('IndexedStack preserves half-entered A1..A3 scores across tab switches', (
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

    await tester.ensureVisible(find.byKey(const Key('quick_score_10')));
    await tester.tap(find.byKey(const Key('quick_score_10')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('quick_score_9')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('quick_score_8')));
    await tester.pump();

    expect(find.text('Terisi 3/6'), findsOneWidget);
    expect(find.text('27'), findsOneWidget);

    await tester.tap(find.byKey(const Key('nav_bar_riwayat')));
    await tester.pumpAndSettle();
    expect(find.text('Riwayat Latihan'), findsOneWidget);

    await tester.tap(find.byKey(const Key('nav_bar_aiInsight')));
    await tester.pumpAndSettle();
    expect(find.text('AI Insight (Aman)'), findsOneWidget);

    await tester.tap(find.byKey(const Key('nav_bar_catat')));
    await tester.pumpAndSettle();
    expect(find.text('Terisi 3/6'), findsOneWidget);
    expect(find.text('27'), findsOneWidget);
  });

  testWidgets('NavigationDrawer shows active Panahan module without Segera placeholders and opens Pengaturan & Data', (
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

    expect(find.byKey(const Key('nav_drawer')), findsOneWidget);
    expect(find.text('Pemanah'), findsOneWidget);
    expect(find.text('Panahan'), findsOneWidget);
    expect(find.text('Pertandingan'), findsOneWidget);
    expect(
      tester.getTopLeft(find.byKey(const Key('drawer_module_archers'))).dy,
      lessThan(
        tester.getTopLeft(find.byKey(const Key('drawer_module_archery'))).dy,
      ),
    );
    expect(
      tester.getTopLeft(find.byKey(const Key('drawer_module_archery'))).dy,
      lessThan(
        tester.getTopLeft(find.byKey(const Key('drawer_module_competitions'))).dy,
      ),
    );
    expect(find.text('Aktif'), findsOneWidget);
    expect(find.text('v$appVersionName'), findsOneWidget);
    expect(find.text('Segera'), findsNothing);

    await tester.tap(find.byKey(const Key('drawer_settings_item')));
    await tester.pumpAndSettle();

    expect(find.text('Pengaturan & Data'), findsOneWidget);
    expect(find.text('Versi'), findsOneWidget);
    expect(find.text(appVersionLabel), findsOneWidget);
    expect(find.text('id.adhikka.keman.tracker'), findsOneWidget);
  });

  testWidgets('3-way theme mode persists in SharedPreferences and renders Light mode cleanly on mobile and DeX', (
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

    // Default Gelap (Dark)
    Brightness currentBrightness() {
      final ctx = tester.element(find.byKey(const Key('nav_bar')));
      return Theme.of(ctx).brightness;
    }

    expect(currentBrightness(), Brightness.dark);

    // Buka Drawer -> ganti ke Terang (Light)
    await tester.tap(find.byKey(const Key('open_drawer_btn')));
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: find.byKey(const Key('drawer_theme_segmented')),
        matching: find.text('Terang'),
      ),
    );
    await tester.pumpAndSettle();

    expect(currentBrightness(), Brightness.light);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString(storageKeyThemeMode), equals('light'));

    // Buka Pengaturan & Data -> ganti ke Sistem
    await tester.tap(find.byKey(const Key('drawer_settings_item')));
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: find.byKey(const Key('settings_theme_segmented')),
        matching: find.text('Sistem'),
      ),
    );
    await tester.pumpAndSettle();
    expect(prefs.getString(storageKeyThemeMode), equals('system'));

    // Pastikan mode Terang juga bersih tanpa overflow di Samsung DeX 1280×800
    await tester.pumpWidget(const SizedBox.shrink());
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1;
    await tester.pumpWidget(
      const KemanTrackerApp(initialThemeMode: ThemeMode.light),
    );
    await tester.pumpAndSettle();

    final dexCtx = tester.element(find.byKey(const Key('nav_rail')));
    expect(Theme.of(dexCtx).brightness, Brightness.light);
    expect(find.byKey(const Key('nav_rail')), findsOneWidget);
  });

  testWidgets('Pengaturan & Data export scope filter operates independently', (
    WidgetTester tester,
  ) async {
    final today = getTodayWib();
    final oldDate = getDateDaysAgoWib(14);
    final storage = StorageService();
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await storage.saveEntries(<ArcherySession>[
      ArcherySession(
        id: 'TRK-TODAY-01',
        dateWib: today,
        bow: defaultBow,
        drawLength: defaultDrawLength,
        technique: defaultTechnique,
        distanceM: 18,
        arrowCount: 6,
        totalScore: 48,
        arrowScores: const <int>[8, 8, 8, 8, 8, 8],
        createdAt: '${today}T08:00:00Z',
      ),
      ArcherySession(
        id: 'TRK-OLD-01',
        dateWib: oldDate,
        bow: defaultBow,
        drawLength: defaultDrawLength,
        technique: defaultTechnique,
        distanceM: 25,
        arrowCount: 6,
        totalScore: 54,
        arrowScores: const <int>[9, 9, 9, 9, 9, 9],
        createdAt: '${oldDate}T08:00:00Z',
      ),
    ]);

    tester.view.physicalSize = const Size(412 * 3, 915 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(KemanTrackerApp(storageService: storage));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('open_drawer_btn')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('drawer_settings_item')));
    await tester.pumpAndSettle();

    // Default Semua -> 2 sesi siap diekspor
    expect(find.textContaining('2 sesi siap diekspor (Semua)'), findsOneWidget);

    // Ubah cakupan ekspor ke Hari Ini -> 1 sesi siap diekspor
    final todayChip = find.byKey(const Key('export_filter_today'));
    await tester.ensureVisible(todayChip);
    await tester.tap(todayChip);
    await tester.pumpAndSettle();
    expect(find.textContaining('1 sesi siap diekspor (Hari Ini)'), findsOneWidget);
  });
}
