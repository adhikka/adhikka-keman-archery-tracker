# Implementation Plan — Modul **`Pemanah`** (Archers) (`v1.2.0+5`)

## Goal Description

Tambahkan modul baru **`Pemanah`** sebagai **modul pertama** di `NavigationDrawer` dan `NavigationRail` Samsung DeX (menggeser modul **`Panahan`** yang ada menjadi modul kedua) di aplikasi Flutter native Android ([flutter_app](flutter_app) pada branch `feat/flutter-archery-tracker`), dirilis sebagai **`v1.2.0+5`** (`v1.2.0-apk`).

Setiap pemanah disimpan *offline-first* dengan **`Nama`**, **akun `@gmail.com` valid & unik**, dan **daftar busur terstruktur (`ArcherBow`: nama, opsional `#` berat tarik, opsional `"` draw length)**.

> *Catatan mockup: Pada implementasi, hanya **`Nama Busur *`** yang wajib; **`Berat Tarik (#)`** dan **`Draw Length (")`** bersifat **opsional** (tanpa tanda `*`).*

```mermaid
flowchart TD
    Home["TrackerHomePage (State: activeModule, archers, activeArcherId)"] --> Storage["StorageService (SharedPreferences)"]
    Storage --> Keys["keman_archers_v1, keman_active_archer_id_v1, keman_active_module_v1"]

    Home --> Drawer["KemanNavigationDrawer (1. Pemanah, 2. Panahan)"]
    Home --> Rail["Samsung DeX NavigationRail (Pemanah, Catat, Riwayat, AI Insight)"]

    Home --> Pemanah["PemanahScreen (Mobile List / DeX Master-Detail)"]
    Pemanah --> Form["ArcherFormSheet (Validasi Gmail + Editor ArcherBow)"]
    Home --> Catat["CatatTab (Quick Bow Chips dari Pemanah Aktif)"]

    Sanitizer["CsvSanitizer (sanitizeText -> REDACTED_EMAIL)"] --> AI["AiInsightClient (Gmail tidak pernah dikirim)"]
```

---

## User Review Required

> [!IMPORTANT]
> **Keputusan Desain yang Telah Disetujui:**
> 1. **Layar awal & persistensi modul (1C):** Modul terakhir yang dibuka disimpan pada `keman_active_module_v1` (instalasi baru default membuka **`Panahan` / `Catat`** agar pencatatan lapangan tetap instan & kompatibel mundur, lalu mengingat **`Pemanah`** atau **`Panahan`** di peluncuran berikutnya).
> 2. **Integrasi ke `Catat` (2B):** Pemanah yang ditandai **`Aktif`** (`keman_active_archer_id_v1`) otomatis menampilkan daftar busurnya sebagai **chip cepat** tepat di bawah kolom **`Busur`** pada [`CatatTab`](flutter_app/lib/screens/tabs/catat_tab.dart). Mengetuk chip mengisi **`Busur`** dengan `bow.name`, dan bila `bow.drawLengthIn != null`, otomatis mengisi **`Draw Length`** juga. Pemanah pertama yang dibuat otomatis menjadi `Aktif` bila belum ada yang dipilih.
> 3. **Skema busur terstruktur (3B):** `ArcherBow` (`id`, `name` wajib, `drawWeightLb` `#` opsional, `drawLengthIn` `"` opsional) dengan dukungan **tambah, edit, dan hapus** penuh di bottom sheet maupun panel detail Samsung DeX.
> 4. **Validasi Gmail ketat (4A):** Trim & lowercase saat disimpan; wajib domain **`@gmail.com`**, validasi bagian lokal (tanpa titik ganda `..`), serta **unik (*case-insensitive*)** antar pemanah.
> 5. **Versi, privasi & branch:** Naik ke **`v1.2.0+5`** (`v1.2.0-apk`) hanya pada **`feat/flutter-archery-tracker`** (`feat/archery-tracker-mvp` tidak disentuh). Akun Gmail diperlakukan sebagai **PII offline-only** (tidak pernah masuk CSV ekspor, backup sesi bersama, atau payload `/api/tracker-insight`), dan `sanitizeText()` diperluas agar menyamarkan pola email menjadi `[REDACTED_EMAIL]`.

---

## Proposed Changes (`feat/flutter-archery-tracker`)

### 1. Sinkronisasi Versi & Enum Modul

#### [MODIFY] [pubspec.yaml](flutter_app/pubspec.yaml)
- Bump `version: 1.1.1+4` → `version: 1.2.0+5` (upgrade *in-place* di Galaxy S26+).

#### [MODIFY] [app_navigation.dart](flutter_app/lib/models/app_navigation.dart)
- Sync `appVersionName = '1.2.0'` dan `appVersionLabel = '1.2.0+5'`.
- Perbarui `AppModule` dengan urutan eksplisit:
  1. `archers('Pemanah', Icons.groups_outlined, Icons.groups)` *(modul pertama)*
  2. `archery('Panahan', Icons.gps_fixed, Icons.gps_fixed)` *(modul kedua)*

#### [MODIFY] [README.md](README.md)
- Perbarui tautan rilis ke `v1.2.0-apk`, dokumentasikan modul **`Pemanah`**, serta kunci penyimpanan baru (`keman_archers_v1`, `keman_active_archer_id_v1`, `keman_active_module_v1`).

---

### 2. Model Profil Pemanah & Busur Terstruktur

#### [NEW] [archer_profile.dart](flutter_app/lib/models/archer_profile.dart)
- Immutable **`ArcherBow`**:
  - `id` (`String`), `name` (`String`, wajib), `drawWeightLb` (`double?`, opsional `> 0`), `drawLengthIn` (`double?`, opsional `> 0`).
  - Helper `formatSpecLabel()` → contoh `40# · 28"`, `42#`, `28"`, atau `''`.
  - `fromJson` mendukung fallback *graceful* bila menemukan string polos lama.
- Immutable **`ArcherProfile`**:
  - `id` (`String`), `name` (`String`), `gmail` (`String`, lowercase trimmed), `bows` (`List<ArcherBow>`), `createdAt` (`String`), `updatedAt` (`String`).
  - Helper `initials` (maks. 2 huruf kapital untuk monogram avatar).
- Helper murni:
  - `generateArcherId()` (`arc-prof-YYYYMMDD-<8 hex>`), `generateBowId()` (`bow-<8 hex>`).
  - `String? validateGmailAddress(String raw, {required List<ArcherProfile> existing, String? excludeArcherId})`:
    - Tolak kosong, spasi internal, selain domain `@gmail.com`, bagian lokal tidak valid (`^[a-z0-9._+-]+$` tanpa `..`, diawali/diakhiri `.`), dan duplikasi *case-insensitive* kecuali `id == excludeArcherId`.

---

### 3. Persistensi Offline & Sanitasi Email (Zero-PII Leak)

#### [MODIFY] [storage_service.dart](flutter_app/lib/services/storage_service.dart)
- Tambah konstanta & helper aman (fallback default saat error):
  - `storageKeyArchers = 'keman_archers_v1'` (`loadArchers()`, `saveArchers(List<ArcherProfile>)`)
  - `storageKeyActiveArcherId = 'keman_active_archer_id_v1'` (`loadActiveArcherId()`, `saveActiveArcherId(String?)`)
  - `storageKeyActiveModule = 'keman_active_module_v1'` (`loadActiveModule()`, `saveActiveModule(AppModule)` — default `AppModule.archery` pada instalasi baru).

#### [MODIFY] [csv_sanitizer.dart](flutter_app/lib/services/csv_sanitizer.dart)
- Tambah regex `_emailRe` dan aturan penyamaran **idempoten** di `sanitizeText()` → **`[REDACTED_EMAIL]`** (kategori `'email'`), diletakkan setelah kredensial URL agar `scheme://user:pass@host` tetap menjadi `[REDACTED_CREDENTIAL]`.
- Data profil `Pemanah` (termasuk Gmail) **tetap terpisah** dan tidak pernah dimasukkan ke CSV latihan, pratinjau payload, maupun `POST /api/tracker-insight`.

---

### 4. Antarmuka Modul `Pemanah` (Mobile & Samsung DeX)

#### [NEW] [archer_form_sheet.dart](flutter_app/lib/widgets/archer_form_sheet.dart)
- Modal bottom sheet Material 3 (`showModalBottomSheet`, `isScrollControlled: true`):
  - Judul dinamis **`Tambah Pemanah`** / **`Edit Pemanah`** + tombol tutup `X`.
  - Input **`Nama Pemanah *`**.
  - Input **`Akun Gmail *`** dengan validasi *live* (hijau **`Alamat @gmail.com valid`** atau pesan error merah kontekstual).
  - Sub-form terstruktur **`Daftar Busur (N)`**:
    - **`Nama Busur *`**, **`Berat Tarik (#)`** *(opsional, numerik desimal)*, **`Draw Length (")`** *(opsional, numerik desimal)*, tombol **`+ Tambah Busur`** / **`Simpan Busur`** saat mode edit, serta chip preset cepat **`+ Turkish Bow · 40# · 28"`**.
    - Daftar baris busur yang sudah ditambahkan dengan ikon busur, pill monospace (`40#` / `28"`), tombol **Edit** (pensil), dan **Hapus** (`×`).
  - Banner privasi: *"Disimpan lokal di perangkat (offline-first). Akun Gmail tidak pernah dikirim ke server."*
  - Aksi bawah: **`Batal`** (outlined) dan **`Simpan Pemanah`** (solid brass).
  - Patuh penuh pada guardrail Flutter 3.50: `package:material_ui/material_ui.dart`, `KemanPalette.of(context)`, `Flexible` + `TextOverflow.ellipsis` untuk lebar `412px`.

#### [NEW] [pemanah_screen.dart](flutter_app/lib/screens/pemanah_screen.dart)
- **Mobile (`< 900dp`):**
  - Kolom pencarian real-time (`Cari nama, Gmail, atau busur...`) + ringkasan **`X Pemanah · Y Busur`**.
  - Daftar kartu pemanah (`#191815` / Light equivalent via `KemanPalette`): monogram avatar, nama, badge **`Aktif`** (atau tombol **`Jadikan Aktif`**), baris Gmail tervalidasi, tombol **Edit** / **Hapus** (dialog konfirmasi wajib `AlertDialog`), serta `Wrap` chip busur terstruktur (`name` + `40# · 28"`).
  - Empty state ramah saat belum ada pemanah atau pencarian tidak cocok.
  - Extended M3 FAB kanan bawah **`+ Tambah Pemanah`** (dengan `padding` bawah list agar kartu terakhir tidak tertutup FAB maupun `SnackBar`).
- **Samsung DeX (`≥ 900dp`):**
  - Tata letak 2 kolom master-detail: kiri (~45%) **`Daftar Pemanah`** + search + `+ Tambah`, kanan (~55%) **`Detail & Busur Pemanah`** untuk pemanah terpilih dengan aksi **`Jadikan Aktif`**, **`Edit`**, **`Hapus`**, dan tambah/edit/hapus **`ArcherBow`** secara *inline*.

---

### 5. Integrasi Navigasi (`Drawer`, `NavigationRail`) & `CatatTab`

#### [MODIFY] [keman_navigation_drawer.dart](flutter_app/lib/widgets/keman_navigation_drawer.dart)
- Bagian **`MODUL`** menampilkan kartu yang dapat diketuk (*tappable*, `Material` + `InkWell` agar ripple bersih) sesuai urutan **`AppModule.values`**:
  1. **`Pemanah`** (`Key('drawer_module_archers')`, subtitle `N pemanah terdaftar`, badge `Aktif` bila aktif)
  2. **`Panahan`** (`Key('drawer_module_archery')`, subtitle `Catat · Riwayat · AI`, badge `Aktif` bila aktif)
- Bagian **`NAVIGASI`** kontekstual:
  - Saat modul **`Pemanah`** aktif: **`Daftar Pemanah`** (terpilih) + **`Pengaturan & Data`**.
  - Saat modul **`Panahan`** aktif: **`Catat`**, **`Riwayat`**, **`AI Insight`** + **`Pengaturan & Data`**.

#### [MODIFY] [tracker_home_page.dart](flutter_app/lib/screens/tracker_home_page.dart)
- Tambah state `_activeModule` (dimuat dari `keman_active_module_v1`, disimpan saat berpindah modul), `_archersNotifier`, dan `_activeArcherIdNotifier`.
- Tambah handler CRUD (`_saveArcher`, `_deleteArcher` dengan `AlertDialog` konfirmasi, `_setActiveArcher`, `_upsertBowForArcher`, `_removeBowFromArcher`), auto-select pemanah pertama sebagai aktif, dan fallback saat pemanah aktif dihapus.
- Gunakan `SnackBar(..., persist: false)` pada semua notifikasi dengan aksi.
- **Mobile (`< 900dp`):** sembunyikan bottom `NavigationBar` saat `_activeModule == AppModule.archers`, dan bungkus `PemanahScreen` + `Panahan` `IndexedStack` di dalam `IndexedStack` tingkat atas agar isian **`Catat`** (`A1..An`) tidak hilang saat berpindah modul.
- **Samsung DeX (`≥ 900dp`):** `NavigationRail` menampilkan **`Pemanah`** di urutan **#1 (index 0)** diikuti **`Catat`**, **`Riwayat`**, **`AI Insight`** (indices 1..3), plus pintasan keyboard **`Ctrl+0`** → `Pemanah` dan **`Ctrl+1/2/3`** otomatis beralih ke `Panahan` pada tab terkait.

#### [MODIFY] [catat_tab.dart](flutter_app/lib/screens/tabs/catat_tab.dart)
- Terima opsional `activeArcher` (`ArcherProfile?`), `onSelectBowPreset` (`ValueChanged<ArcherBow>`), dan `onOpenArchers` (`VoidCallback`).
- Bila `activeArcher != null`: tampilkan chip ringkas pemanah aktif (mengetuknya membuka **`Pemanah`**) dan tepat di bawah field **`Busur`** tampilkan `Wrap` chip busur terstruktur (`bow.name · 40# · 28"`). Mengetuk chip mengisi `bowController.text = bow.name` dan bila `bow.drawLengthIn != null`, mengisi `drawLengthController.text` (`28"` / `29"` dst.).

---

### 6. Pengujian, Rilis APK & Sinkronisasi `main`

#### [NEW] [pemanah_module_test.dart](flutter_app/test/pemanah_module_test.dart)
- **Unit tests:**
  - `validateGmailAddress()`: valid `@gmail.com`, tolak domain non-gmail, tolak `..` / spasi / format rusak, tolak duplikat *case-insensitive*, izinkan edit Gmail milik sendiri.
  - `ArcherBow` & `ArcherProfile` JSON round-trip (termasuk busur tanpa `#`/`"` dan fallback string).
- **Widget tests (`412×915` Dark & Light + `1280×800` DeX):**
  - Urutan `NavigationDrawer`: **`Pemanah`** di atas **`Panahan`**.
  - Perpindahan modul & persistensi `keman_active_module_v1`, plus **`IndexedStack`** menjaga skor setengah jadi di `Catat` saat berpindah `Panahan ↔ Pemanah`.
  - Tambah pemanah dengan validasi Gmail & busur terstruktur (`40#`, `28"`), pencarian real-time, edit & hapus dengan dialog konfirmasi, serta master-detail di DeX `1280×800`.
  - Integrasi `Catat`: menandai pemanah aktif lalu mengetuk chip busurnya otomatis mengisi **`Busur`** dan **`Draw Length`**.

#### [MODIFY] [csv_sanitizer_test.dart](flutter_app/test/csv_sanitizer_test.dart) & [navigation_theme_test.dart](flutter_app/test/navigation_theme_test.dart)
- Tambah uji penyamaran email idempoten (`[REDACTED_EMAIL]`) tanpa merusak `scheme://user:pass@host` di `csv_sanitizer_test.dart`.
- Perbarui ekspektasi `NavigationDrawer` di `navigation_theme_test.dart` untuk memverifikasi `Pemanah` tampil sebagai modul pertama di atas `Panahan`.

#### Rilis & Docs Sync (setelah verifikasi lulus)
1. *(Opsional bersama persetujuan `learning_proposal.md`):* terapkan pembaruan `.agents/rules/flutter-conventions.md` dan `.agents/skills/flutter-apk-release/SKILL.md`.
2. Jalankan `/flutter-apk-release` pada **`feat/flutter-archery-tracker`** → rilis **`v1.2.0-apk`**.
3. Jalankan `/main-docs-sync` via PR ke `main` (memperbarui `AGENTS.md`, `README.md`, `docs/use-cases.md` + `UC-10`, dan arsip `docs/plans/pemanah_module_plan.md`).

---

## Verification Plan

### Automated Verification
Di `flutter_app`:
```bash
/opt/flutter/bin/flutter analyze --no-pub
/opt/flutter/bin/flutter test --no-pub
```
Branch hygiene & release check:
```bash
git ls-tree --name-only HEAD
gh release view v1.2.0-apk --repo adhikka/adhikka-keman-archery-tracker --json tagName,name,url,assets
```

### Manual Verification (Samsung Galaxy S26+ & DeX)
1. Install `keman-tracker-v1.2.0-arm64-release.apk` di atas `v1.1.1`; pastikan data sesi & preferensi tema/timeline tetap utuh.
2. Buka `NavigationDrawer`: pastikan **`Pemanah`** ada di urutan **#1** dan **`Panahan`** di **#2**.
3. Tambahkan pemanah baru dengan Gmail valid + 2 busur terstruktur (`40#` / `28"` dan busur tanpa bobot opsional); uji penolakan `@yahoo.com` & Gmail duplikat.
4. Tandai pemanah sebagai **`Aktif`**, pindah ke **`Panahan` → `Catat`**, ketuk chip busur dan pastikan **`Busur`** + **`Draw Length`** terisi otomatis.
5. Tutup & buka ulang aplikasi dari tab **`Pemanah`** untuk memastikan modul terakhir dipulihkan (`keman_active_module_v1`).
6. Uji tema **Gelap** & **Terang** pada S26+ portrait (`412×915`) dan DeX (`1280×800`).
