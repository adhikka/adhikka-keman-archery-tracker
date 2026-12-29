import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tracker/main.dart';

void main() {
  testWidgets('Keman Tracker renders banner, defaults, live sanitization, and save flow', (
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

    expect(find.text('Keman Tracker'), findsOneWidget);
    expect(
      find.text('Pastikan catatan log sudah disanitasi sebelum diekspor.'),
      findsOneWidget,
    );
    expect(find.text('laminated Turkish bow / Allawn Archery'), findsOneWidget);
    expect(find.text('thumb-draw'), findsOneWidget);

    // Isi A1..A6 = 8 menggunakan tombol ketuk cepat (Total Skor = 48, Rata-rata = 8,00)
    final q8 = find.byKey(const Key('quick_score_8'));
    await tester.ensureVisible(q8);
    for (var i = 0; i < 6; i += 1) {
      await tester.tap(q8);
      await tester.pump();
    }
    expect(find.text('48'), findsOneWidget);
    expect(find.text('Rata-rata: 8,00 poin / panah'), findsOneWidget);

    // Masukkan catatan rilis yang mengandung IP/port & API key
    final notesField = find.byKey(const Key('notes_input'));
    await tester.ensureVisible(notesField);
    await tester.enterText(
      notesField,
      'cek 192.168.1.5:8080 api_key=sk-test1234567890abcdef',
    );
    await tester.pump();
    expect(find.textContaining('Terdeteksi 2 pola sensitif'), findsOneWidget);

    // Simpan sesi dan pastikan nilai tersanitasi & badge A1:8 tampil
    await tester.ensureVisible(find.text('Simpan Sesi'));
    await tester.tap(find.text('Simpan Sesi'));
    await tester.pumpAndSettle();

    expect(find.textContaining('[REDACTED_IP_PORT]'), findsOneWidget);
    expect(find.textContaining('[REDACTED_API_KEY]'), findsOneWidget);
    expect(find.textContaining('192.168.1.5:8080'), findsNothing);
    expect(find.textContaining('sk-test1234567890abcdef'), findsNothing);
    expect(find.text('A1:8'), findsOneWidget);
    expect(find.text('A6:8'), findsOneWidget);

    // Pastikan Grafik Tren Latihan berada tepat di bawah Riwayat Latihan & di atas AI Insight (Aman)
    final historyY = tester.getTopLeft(find.text('Riwayat Latihan')).dy;
    final trendY = tester.getTopLeft(find.text('Grafik Tren Latihan')).dy;
    final aiY = tester.getTopLeft(find.text('AI Insight (Aman)')).dy;
    expect(trendY, greaterThan(historyY));
    expect(aiY, greaterThan(trendY));
    expect(find.text('48 pts'), findsWidgets);

    // Pastikan tombol Batal AI tidak muncul saat idle
    expect(find.text('Batal'), findsNothing);

    // Buka dialog konfirmasi Reset Harian
    await tester.ensureVisible(find.text('Reset Harian'));
    await tester.tap(find.text('Reset Harian'));
    await tester.pumpAndSettle();
    expect(find.text('Konfirmasi Reset Harian'), findsOneWidget);
    await tester.tap(find.text('Batal'));
    await tester.pumpAndSettle();
    expect(find.text('Konfirmasi Reset Harian'), findsNothing);
  });

  testWidgets('DeX wide layout places Grafik Tren Latihan below Riwayat Latihan without overflow', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(const KemanTrackerApp());
    await tester.pumpAndSettle();

    final historyY = tester.getTopLeft(find.text('Riwayat Latihan')).dy;
    final trendY = tester.getTopLeft(find.text('Grafik Tren Latihan')).dy;
    final aiY = tester.getTopLeft(find.text('AI Insight (Aman)')).dy;
    expect(trendY, greaterThan(historyY));
    expect(aiY, greaterThan(trendY));
  });
}
