import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tracker/main.dart';
import 'package:tracker/widgets/arrow_scores_input.dart';

void main() {
  test('ArrowScoreInputFormatter accepts 0..10 and rejects invalid values', () {
    const formatter = ArrowScoreInputFormatter();
    TextEditingValue apply(String candidate) {
      return formatter.formatEditUpdate(
        const TextEditingValue(text: ''),
        TextEditingValue(text: candidate),
      );
    }

    for (final ok in <String>['', '0', '1', '2', '5', '9', '10']) {
      expect(apply(ok).text, equals(ok), reason: 'Should accept "$ok"');
    }

    for (final bad in <String>['11', '99', '00', '05', '-1', 'abc', '100']) {
      expect(apply(bad).text, equals(''), reason: 'Should reject "$bad"');
    }
  });

  testWidgets('changing Jumlah Anak Panah resizes A1..An dynamically and preserves prefix', (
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

    expect(find.byKey(const Key('arrow_input_1')), findsOneWidget);
    expect(find.byKey(const Key('arrow_input_6')), findsOneWidget);
    expect(find.byKey(const Key('arrow_input_7')), findsNothing);

    // Isi A1=10, A2=9, A3=8 menggunakan tombol ketuk cepat
    await tester.ensureVisible(find.byKey(const Key('quick_score_10')));
    await tester.tap(find.byKey(const Key('quick_score_10')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('quick_score_9')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('quick_score_8')));
    await tester.pump();

    expect(find.text('27'), findsOneWidget);
    expect(find.text('Rata-rata: 4,50 poin / panah'), findsOneWidget);

    // Ubah Jumlah Anak Panah 6 -> 10
    final countField = find.byKey(const Key('arrow_count_input'));
    await tester.ensureVisible(countField);
    await tester.enterText(countField, '10');
    await tester.pump();

    expect(find.byKey(const Key('arrow_input_10')), findsOneWidget);
    expect(find.text('Terisi 3/10'), findsOneWidget);
    expect(find.text('27'), findsOneWidget);
    expect(find.text('Rata-rata: 2,70 poin / panah'), findsOneWidget);

    // Ubah Jumlah Anak Panah 10 -> 4 (prefix A1..A3 tetap tersimpan)
    await tester.enterText(countField, '4');
    await tester.pump();

    expect(find.byKey(const Key('arrow_input_4')), findsOneWidget);
    expect(find.byKey(const Key('arrow_input_5')), findsNothing);
    expect(find.text('Terisi 3/4'), findsOneWidget);
    expect(find.text('27'), findsOneWidget);
    expect(find.text('Rata-rata: 6,75 poin / panah'), findsOneWidget);
  });

  testWidgets('keyboard auto-advance waits on 1 so typing 10 works smoothly', (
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

    final a1 = find.byKey(const Key('arrow_input_1'));
    final a2 = find.byKey(const Key('arrow_input_2'));
    final a3 = find.byKey(const Key('arrow_input_3'));

    await tester.ensureVisible(a1);
    await tester.tap(a1);
    await tester.enterText(a1, '9');
    await tester.pump();

    // Skor 9 langsung memindahkan fokus ke A2
    expect(find.text('Ketuk cepat (target: A2):'), findsOneWidget);

    // Mengetik 1 tetap menahan fokus di A2 agar bisa menjadi 10
    await tester.enterText(a2, '1');
    await tester.pump();
    expect(find.text('Ketuk cepat (target: A2):'), findsOneWidget);

    // Melengkapi menjadi 10 langsung memindahkan fokus ke A3
    await tester.enterText(a2, '10');
    await tester.pump();
    expect(find.text('Ketuk cepat (target: A3):'), findsOneWidget);
    final a3Widget = tester.widget<TextField>(a3);
    expect(a3Widget.focusNode?.hasFocus, isTrue);
  });

  testWidgets('blocks save when any arrow is empty and toggles >12 badges in Riwayat Latihan', (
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

    // Coba simpan saat A1..A6 masih kosong
    await tester.ensureVisible(find.text('Simpan Sesi'));
    await tester.tap(find.text('Simpan Sesi'));
    await tester.pumpAndSettle();
    expect(find.textContaining('belum diisi: A1'), findsOneWidget);

    // Pilih preset 18 panah lalu isi semua dengan 7
    final preset18 = find.byKey(const Key('arrow_count_preset_18'));
    await tester.ensureVisible(preset18);
    await tester.tap(preset18);
    await tester.pump();

    final q7 = find.byKey(const Key('quick_score_7'));
    await tester.ensureVisible(q7);
    for (var i = 0; i < 18; i += 1) {
      await tester.tap(q7);
      await tester.pump();
    }

    expect(find.text('Terisi 18/18'), findsOneWidget);
    expect(find.text('126'), findsOneWidget);
    expect(find.text('Rata-rata: 7,00 poin / panah'), findsOneWidget);

    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Simpan Sesi'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Simpan Sesi'));
    await tester.pumpAndSettle();

    // Pindah ke tab Riwayat untuk memeriksa badge A1..An
    await tester.tap(find.byKey(const Key('nav_bar_riwayat')));
    await tester.pumpAndSettle();

    // Di Riwayat Latihan, >12 panah default terlipat (+6 lainnya)
    expect(find.text('A1:7'), findsOneWidget);
    expect(find.text('A12:7'), findsOneWidget);
    expect(find.text('A13:7'), findsNothing);
    expect(find.text('+6 lainnya'), findsOneWidget);

    await tester.ensureVisible(find.text('+6 lainnya'));
    await tester.tap(find.text('+6 lainnya'));
    await tester.pumpAndSettle();

    expect(find.text('A18:7'), findsOneWidget);
    expect(find.text('Ringkas'), findsOneWidget);
  });
}
