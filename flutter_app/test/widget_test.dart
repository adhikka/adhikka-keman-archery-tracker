import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tracker/main.dart';

void main() {
  testWidgets('Galaxy S26+ mobile flow: M3 tabs, save with sanitization, Riwayat + Grafik, AI Insight, and Pengaturan & Data', (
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

    // Mobile menggunakan NavigationBar (bukan NavigationRail)
    expect(find.byKey(const Key('nav_bar')), findsOneWidget);
    expect(find.byKey(const Key('nav_rail')), findsNothing);
    expect(find.text('Keman Tracker'), findsOneWidget);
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

    // Simpan sesi: tetap di Catat & tampilkan SnackBar aksi 'Lihat Riwayat'
    await tester.ensureVisible(find.text('Simpan Sesi'));
    await tester.tap(find.text('Simpan Sesi'));
    await tester.pumpAndSettle();
    expect(find.text('Lihat Riwayat'), findsOneWidget);
    expect(find.text('Simpan Sesi'), findsOneWidget);
    expect(find.text('Input Sesi Cepat'), findsNWidgets(2));

    // Ketuk 'Lihat Riwayat' untuk pindah ke tab Riwayat
    await tester.tap(find.text('Lihat Riwayat'));
    await tester.pumpAndSettle();

    expect(find.textContaining('[REDACTED_IP_PORT]'), findsOneWidget);
    expect(find.textContaining('[REDACTED_API_KEY]'), findsOneWidget);
    expect(find.textContaining('192.168.1.5:8080'), findsNothing);
    expect(find.textContaining('sk-test1234567890abcdef'), findsNothing);
    expect(find.text('A1:8'), findsOneWidget);
    expect(find.text('A6:8'), findsOneWidget);
    expect(find.text('Rata-rata: 8,00 / panah'), findsOneWidget);

    // Grafik Tren Latihan berada tepat di bawah Riwayat Latihan pada mobile
    final historyY = tester.getTopLeft(find.text('Riwayat Latihan')).dy;
    final trendY = tester.getTopLeft(find.text('Grafik Tren Latihan')).dy;
    expect(trendY, greaterThan(historyY));
    expect(find.text('48 pts'), findsWidgets);

    // Pindah ke tab AI Insight: banner wajib tampil & tombol Batal tersembunyi saat idle
    await tester.tap(find.byKey(const Key('nav_bar_aiInsight')));
    await tester.pumpAndSettle();
    expect(find.text('AI Insight (Aman)'), findsOneWidget);
    expect(
      find.text('Pastikan catatan log sudah disanitasi sebelum diekspor.'),
      findsOneWidget,
    );
    expect(find.text('Batal'), findsNothing);
    expect(find.text('URL Backend AI belum diatur'), findsOneWidget);

    // Ketuk 'Atur URL' membuka halaman Pengaturan & Data
    await tester.tap(find.byKey(const Key('ai_configure_url_btn')));
    await tester.pumpAndSettle();
    expect(find.text('Pengaturan & Data'), findsOneWidget);
    expect(
      find.text('Pastikan catatan log sudah disanitasi sebelum diekspor.'),
      findsOneWidget,
    );

    // Simpan URL backend
    final urlField = find.byKey(const Key('settings_backend_url_input'));
    await tester.enterText(urlField, 'https://api.contoh-panahan.id');
    await tester.tap(find.byKey(const Key('settings_save_url_btn')));
    await tester.pumpAndSettle();
    expect(find.text('URL Backend AI berhasil disimpan.'), findsOneWidget);

    // Buka dialog konfirmasi Reset Harian
    final resetBtn = find.byKey(const Key('settings_reset_daily_btn'));
    await tester.ensureVisible(resetBtn);
    await tester.tap(resetBtn);
    await tester.pumpAndSettle();
    expect(find.text('Konfirmasi Reset Harian'), findsOneWidget);
    await tester.tap(find.text('Batal'));
    await tester.pumpAndSettle();
    expect(find.text('Konfirmasi Reset Harian'), findsNothing);

    // Kembali ke tab AI Insight dan pastikan host URL tampil
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('api.contoh-panahan.id'), findsOneWidget);
  });

  testWidgets('Samsung DeX wide layout uses NavigationRail and places Grafik beside Riwayat without overflow', (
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

    expect(find.byKey(const Key('nav_rail')), findsOneWidget);
    expect(find.byKey(const Key('nav_bar')), findsNothing);
    expect(find.text('Sesi Terbaru Hari Ini'), findsOneWidget);

    // Pindah ke tab Riwayat melalui NavigationRail
    final railRiwayat = find.descendant(
      of: find.byKey(const Key('nav_rail')),
      matching: find.text('Riwayat'),
    );
    await tester.tap(railRiwayat);
    await tester.pumpAndSettle();

    final historyTopLeft = tester.getTopLeft(find.text('Riwayat Latihan'));
    final trendTopLeft = tester.getTopLeft(find.text('Grafik Tren Latihan'));
    expect(trendTopLeft.dx, greaterThan(historyTopLeft.dx));

    // Pindah ke tab AI Insight melalui NavigationRail
    final railAi = find.descendant(
      of: find.byKey(const Key('nav_rail')),
      matching: find.text('AI Insight'),
    );
    await tester.tap(railAi);
    await tester.pumpAndSettle();
    expect(find.text('AI Insight (Aman)'), findsOneWidget);
    expect(find.text('Siap Menganalisis Sesi Tersanitasi'), findsOneWidget);
  });
}
