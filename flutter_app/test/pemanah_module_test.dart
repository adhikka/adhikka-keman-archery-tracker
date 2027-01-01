import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tracker/main.dart';
import 'package:tracker/models/app_navigation.dart';
import 'package:tracker/models/archer_profile.dart';
import 'package:tracker/models/archery_session.dart';
import 'package:tracker/services/storage_service.dart';

void main() {
  group('ArcherProfile & strict Gmail validation unit tests', () {
    test('validateGmailAddress enforces strict unique @gmail.com', () {
      final existing = <ArcherProfile>[
        const ArcherProfile(
          id: 'a1',
          name: 'Adhikka Pratama',
          gmail: 'adhikka.keman@gmail.com',
          createdAt: '2027-01-01T00:00:00Z',
          updatedAt: '2027-01-01T00:00:00Z',
        ),
      ];

      expect(validateGmailAddress('raka.archery@gmail.com', existing: existing), isNull);
      expect(validateGmailAddress('  RAKA+bow@GMAIL.COM ', existing: existing), isNull);
      expect(validateGmailAddress('', existing: existing), isNotNull);
      expect(validateGmailAddress('user@yahoo.com', existing: existing), isNotNull);
      expect(validateGmailAddress('user@googlemail.com', existing: existing), isNotNull);
      expect(validateGmailAddress('bad..dot@gmail.com', existing: existing), isNotNull);
      expect(validateGmailAddress('.leading@gmail.com', existing: existing), isNotNull);
      expect(validateGmailAddress('has space@gmail.com', existing: existing), isNotNull);
      expect(
        validateGmailAddress('ADHIKKA.KEMAN@gmail.com', existing: existing),
        contains('sudah terdaftar'),
      );
      expect(
        validateGmailAddress(
          'adhikka.keman@gmail.com',
          existing: existing,
          excludeArcherId: 'a1',
        ),
        isNull,
      );
    });

    test('ArcherBow and ArcherProfile JSON round-trip and string fallback', () {
      final profile = ArcherProfile(
        id: 'arc-prof-20270101-test1234',
        name: 'Adhikka Pratama',
        gmail: 'adhikka.keman@gmail.com',
        bows: const <ArcherBow>[
          ArcherBow(
            id: 'bow-1',
            name: defaultBow,
            drawWeightLb: 40,
            drawLengthIn: 28,
          ),
          ArcherBow(id: 'bow-2', name: 'Manchu Bow'),
        ],
        createdAt: '2027-01-01T01:00:00Z',
        updatedAt: '2027-01-01T01:00:00Z',
      );

      final decoded = ArcherProfile.fromJson(profile.toJson());
      expect(decoded.name, equals('Adhikka Pratama'));
      expect(decoded.gmail, equals('adhikka.keman@gmail.com'));
      expect(decoded.initials, equals('AP'));
      expect(decoded.bows.length, equals(2));
      expect(decoded.bows.first.specSummary, equals('40# · 28"'));
      expect(decoded.bows.last.specSummary, isEmpty);

      final legacyBow = ArcherBow.fromJson('Tatar Bow Legacy');
      expect(legacyBow.name, equals('Tatar Bow Legacy'));
      expect(legacyBow.drawWeightLb, isNull);
      expect(legacyBow.drawLengthIn, isNull);
    });
  });

  group('Pemanah module widget tests', () {
    testWidgets('Drawer puts Pemanah #1 above Panahan #2, persists last module, preserves Catat scores, and supports CRUD + Catat presets', (
      WidgetTester tester,
    ) async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final storage = StorageService();

      tester.view.physicalSize = const Size(412 * 3, 915 * 3);
      tester.view.devicePixelRatio = 3;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(KemanTrackerApp(storageService: storage));
      await tester.pumpAndSettle();

      // Isi 2 anak panah di Catat terlebih dahulu untuk uji IndexedStack lintas modul
      await tester.ensureVisible(find.byKey(const Key('quick_score_10')));
      await tester.tap(find.byKey(const Key('quick_score_10')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('quick_score_9')));
      await tester.pump();
      expect(find.text('Terisi 2/6'), findsOneWidget);

      // Buka Drawer dan pastikan Pemanah di atas Panahan
      await tester.tap(find.byKey(const Key('open_drawer_btn')));
      await tester.pumpAndSettle();
      expect(
        tester.getTopLeft(find.byKey(const Key('drawer_module_archers'))).dy,
        lessThan(
          tester.getTopLeft(find.byKey(const Key('drawer_module_archery'))).dy,
        ),
      );

      // Pindah ke modul Pemanah dan cek persistensi
      await tester.tap(find.byKey(const Key('drawer_module_archers')));
      await tester.pumpAndSettle();
      expect(find.text('Belum ada pemanah terdaftar.'), findsOneWidget);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString(storageKeyActiveModule), equals(AppModule.archers.name));

      // Tambah pemanah via FAB -> uji validasi non-gmail dulu
      await tester.tap(find.byKey(const Key('add_archer_fab')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('archer_name_field')), 'Adhikka Pratama');
      await tester.enterText(find.byKey(const Key('archer_gmail_field')), 'adhikka@yahoo.com');
      await tester.pump();
      expect(
        find.text('Gunakan alamat akun @gmail.com yang valid.'),
        findsOneWidget,
      );

      await tester.tap(find.byKey(const Key('save_archer_btn')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('save_archer_btn')), findsOneWidget);

      // Perbaiki menjadi Gmail valid + tambah 1 busur terstruktur + 1 busur tanpa spek opsional
      await tester.enterText(
        find.byKey(const Key('archer_gmail_field')),
        'Adhikka.Keman@gmail.com',
      );
      await tester.pump();
      expect(find.text('Alamat @gmail.com valid'), findsOneWidget);

      await tester.enterText(
        find.byKey(const Key('bow_name_field')),
        'Tatar Bow / Alibow',
      );
      await tester.enterText(find.byKey(const Key('bow_weight_field')), '42');
      await tester.enterText(find.byKey(const Key('bow_draw_length_field')), '29');
      await tester.ensureVisible(find.byKey(const Key('bow_submit_btn')));
      await tester.tap(find.byKey(const Key('bow_submit_btn')));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const Key('bow_name_field')),
        'Manchu Practice Bow',
      );
      await tester.ensureVisible(find.byKey(const Key('bow_submit_btn')));
      await tester.tap(find.byKey(const Key('bow_submit_btn')));
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.byKey(const Key('save_archer_btn')));
      await tester.tap(find.byKey(const Key('save_archer_btn')));
      await tester.pumpAndSettle();

      // Pemanah pertama otomatis Aktif, email dinormalisasi lowercase
      expect(find.text('Adhikka Pratama'), findsOneWidget);
      expect(find.text('adhikka.keman@gmail.com'), findsOneWidget);
      expect(find.text('Aktif'), findsOneWidget);
      expect(find.text('Tatar Bow / Alibow · 42# · 29"'), findsOneWidget);
      expect(find.text('Manchu Practice Bow'), findsOneWidget);

      // Pencarian real-time
      await tester.enterText(find.byKey(const Key('pemanah_search_field')), 'Manchu');
      await tester.pumpAndSettle();
      expect(find.text('Adhikka Pratama'), findsOneWidget);
      await tester.enterText(find.byKey(const Key('pemanah_search_field')), 'tidakada');
      await tester.pumpAndSettle();
      expect(find.textContaining('Tidak ada pemanah'), findsOneWidget);
      await tester.enterText(find.byKey(const Key('pemanah_search_field')), '');
      await tester.pumpAndSettle();

      // Kembali ke Panahan -> skor A1..A2 tetap utuh & preset busur pemanah aktif mengisi Busur + DL
      await tester.tap(find.byKey(const Key('open_drawer_btn')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('drawer_module_archery')));
      await tester.pumpAndSettle();

      expect(find.text('Terisi 2/6'), findsOneWidget);
      expect(find.text('Pemanah aktif: Adhikka Pratama'), findsOneWidget);
      final bowChip = find.text('Tatar Bow / Alibow · 42# · 29"');
      await tester.ensureVisible(bowChip);
      await tester.tap(bowChip);
      await tester.pumpAndSettle();

      expect(find.text('Tatar Bow / Alibow'), findsWidgets);
      expect(find.text('29"'), findsWidgets);

      // Hapus pemanah melalui dialog konfirmasi
      final changeArcherBtn = find.byKey(const Key('catat_change_archer_btn'));
      await tester.ensureVisible(changeArcherBtn);
      await tester.pumpAndSettle();
      await tester.tap(changeArcherBtn);
      await tester.pumpAndSettle();
      final savedArchers = await storage.loadArchers();
      expect(savedArchers.length, equals(1));
      await tester.tap(find.byKey(Key('delete_archer_${savedArchers.first.id}')));
      await tester.pumpAndSettle();
      expect(find.text('Hapus Pemanah?'), findsOneWidget);
      await tester.tap(find.byKey(const Key('confirm_delete_archer_btn')));
      await tester.pumpAndSettle();
      expect(find.text('Belum ada pemanah terdaftar.'), findsOneWidget);
    });

    testWidgets('Samsung DeX 1280x800 Light mode puts Pemanah first on NavigationRail with master-detail inline bow add', (
      WidgetTester tester,
    ) async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final storage = StorageService();
      await storage.saveArchers(const <ArcherProfile>[
        ArcherProfile(
          id: 'dex-a1',
          name: 'Adhikka Pratama',
          gmail: 'adhikka.keman@gmail.com',
          bows: <ArcherBow>[
            ArcherBow(
              id: 'dex-b1',
              name: defaultBow,
              drawWeightLb: 40,
              drawLengthIn: 28,
            ),
          ],
          createdAt: '2027-01-01T00:00:00Z',
          updatedAt: '2027-01-01T00:00:00Z',
        ),
      ]);
      await storage.saveActiveArcherId('dex-a1');
      await storage.saveActiveModule(AppModule.archers);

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

      // Pemanah tampil di atas Catat pada NavigationRail
      final railPemanah = find.descendant(
        of: find.byKey(const Key('nav_rail')),
        matching: find.text('Pemanah'),
      );
      final railCatat = find.descendant(
        of: find.byKey(const Key('nav_rail')),
        matching: find.text('Catat'),
      );
      expect(tester.getTopLeft(railPemanah).dy, lessThan(tester.getTopLeft(railCatat).dy));

      // Kolom kanan berdampingan dengan kolom kiri (master-detail)
      expect(
        tester.getTopLeft(find.text('Detail & Busur Pemanah')).dx,
        greaterThan(tester.getTopLeft(find.text('Daftar Pemanah')).dx),
      );

      // Tambah busur terstruktur secara inline di DeX
      await tester.enterText(
        find.byKey(const Key('dex_inline_bow_name')),
        'Korean Bow 38',
      );
      await tester.enterText(find.byKey(const Key('dex_inline_bow_weight')), '38');
      await tester.enterText(find.byKey(const Key('dex_inline_bow_length')), '28');
      await tester.tap(find.byKey(const Key('dex_inline_bow_submit')));
      await tester.pumpAndSettle();

      expect(find.text('Korean Bow 38'), findsOneWidget);
      expect(find.text('38# · 28"'), findsOneWidget);
    });
  });
}
