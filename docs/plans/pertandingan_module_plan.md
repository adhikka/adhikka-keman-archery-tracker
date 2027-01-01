# Implementation Plan — Modul **`Pertandingan`** (Competition Archery) (`v1.3.0+6`)

## Goal Description

Tambahkan modul **`Pertandingan`** sebagai **modul ke-3** di `NavigationDrawer` dan `NavigationRail` Samsung DeX (setelah **#1 `Pemanah`** dan **#2 `Panahan`**) pada branch `feat/flutter-archery-tracker` (`v1.3.0+6` → rilis **`v1.3.0-apk`**), mencakup pembuatan acara 3 langkah, klasemen & input skor kualifikasi/kumulatif, serta bagan gugur head-to-head yang dapat dimainkan penuh secara *offline-first*.

```mermaid
flowchart TD
    Home["TrackerHomePage (activeModule, competitions)"] --> Storage["StorageService (keman_competitions_v1, keman_active_module_v1)"]
    Home --> Drawer["KemanNavigationDrawer (1. Pemanah, 2. Panahan, 3. Pertandingan)"]
    Home --> Rail["Samsung DeX NavigationRail (Pemanah, Catat, Riwayat, AI Insight, Pertandingan)"]

    Home --> Hub["PertandinganScreen (Hub Filter Status + DeX 2-Kolom)"]
    Hub --> Wizard["CompetitionCreateWizard (1. Info -> 2. Format -> 3. Peserta)"]
    Wizard -.->|"Inline + Pemanah Baru"| ArcherSheet["showArcherFormSheet (Modul Pemanah)"]

    Hub --> Detail["CompetitionDetailScreen (Klasemen + Skor + Bagan Gugur + Podium)"]
    Detail --> Engine["CompetitionEngine (Seeding, BYE, Set/Kumulatif, Shoot-Off)"]
```

---

## Keputusan Desain yang Disetujui

> [!IMPORTANT]
> **Keputusan Desain & Aturan Laga Gugur:**
> - **Urutan modul konsisten:** **#1 `Pemanah`**, **#2 `Panahan`**, **#3 `Pertandingan`** (`Icons.emoji_events_outlined` / `Icons.emoji_events`, pintasan **`Ctrl+4`**).
> - **Mode skor per panah:** Dapat dipilih di Langkah 2 — **`Hit / Miss (1/0)`** atau **`Poin Target (0–10)`**.
> - **Aturan laga gugur Head-to-Head:** **Keduanya dapat dipilih langsung di Langkah 2** saat memilih `Kualifikasi + Gugur Head-to-Head`, dengan default **`Sistem Set (Target 6 Poin)`**:
>
>   | Opsi Aturan Laga | Cocok Untuk | Mekanisme Pemenang | Tie-Break |
>   | :--- | :--- | :--- | :--- |
>   | **`Sistem Set` *(default)*** | Turnamen formal (standar panahan tradisional/FESPATI/WA) | Menang set `2` poin, seri `1`, kalah `0`; pertama mencapai **`6` poin set** menang (maks. 5 set) | *Shoot-off* 1 anak panah saat skor **`5–5`** |
>   | **`Total Kumulatif (1 Rambahan)`** | Latber cepat & durasi terbatas | 1 rambahan (jumlah panah sesuai acara); total kena/poin tertinggi langsung menang | *Shoot-off* 1 anak panah saat seri |
>
> - **Peserta & Privasi:** Langkah 3 menyertakan pintasan **`Pemanah Baru`** (*inline* memakai `showArcherFormSheet`). Profil peserta hanya menyimpan *snapshot* `archerId`, `displayName`, `bowName`, dan `bowSpec` — **alamat Gmail tidak pernah disimpan, ditampilkan, atau diekspor di modul `Pertandingan`**, dan menghapus pemanah dari `Pemanah` tidak merusak arsip pertandingan lama.
> - **Cakupan & Versi:** Rilis penuh (*playable*) sebagai **`v1.3.0+6`** (`v1.3.0-apk`) hanya pada **`feat/flutter-archery-tracker`** (`feat/archery-tracker-mvp` tidak disentuh), diikuti PR dokumentasi `main` (**`UC-11`**).

---

## Proposed Changes (`feat/flutter-archery-tracker`)

### 1. Sinkronisasi Versi & Enum Modul

#### [MODIFY] [`flutter_app/pubspec.yaml`](../../flutter_app/pubspec.yaml)
- Bump `version: 1.2.0+5` → `version: 1.3.0+6` (upgrade *in-place* di Galaxy S26+).

#### [MODIFY] [`flutter_app/lib/models/app_navigation.dart`](../../flutter_app/lib/models/app_navigation.dart)
- Sync `appVersionName = '1.3.0'` dan `appVersionLabel = '1.3.0+6'`.
- Tambah `AppModule.competitions('Pertandingan', Icons.emoji_events_outlined, Icons.emoji_events)` sebagai entri ke-3 setelah `archers` dan `archery`.

#### [MODIFY] [`README.md`](../../README.md)
- Perbarui tautan rilis ke `v1.3.0-apk`, dokumentasikan 3 modul aktif, kunci `keman_competitions_v1`, dan pintasan `Ctrl+4`.

---

### 2. Model Data & Mesin Turnamen Murni Dart

#### [NEW] `flutter_app/lib/models/competition.dart`
- Enum domain: `CompetitionFormat` (`cumulativeHitCount`, `qualificationKnockout`), `CompetitionScoringMode` (`hitMiss`, `targetPoints`), `KnockoutMatchRule` (`setSystem`, `singleRoundCumulative`), `CompetitionStatus` (`upcoming`, `ongoing`, `completed`).
- Model immutable dengan `toJson()` / `fromJson()` dan `copyWith()`:
  - `CompetitionParticipant` (`archerId`, `displayName`, `bowName`, `bowSpec` — **tanpa Gmail**).
  - `QualificationRoundScore` (`roundNumber`, `values: List<int>` — `0/1` untuk `hitMiss` atau `0..10` untuk `targetPoints`).
  - `QualificationStanding` (`seed`, `participant`, `completedRounds`, `arrowsShot`, `totalHits`, `totalPoints`, `lastRoundTotal`, `primaryTotal`).
  - `KnockoutSetScore` (`setNumber`, `scoreA`, `scoreB`).
  - `KnockoutMatch` (ID, babak, flag `isBronzeMatch`, peserta A/B, seed, `isBye`, `setScores`, `cumulativeA/B`, `setPointsA/B`, `shootOffWinnerId`, `winnerId`, `loserId`, routing pemenang/kalah).
  - `CompetitionPodium` (`first`, `second`, `third`).
  - `CompetitionEvent` (metadata acara, format, aturan, peserta, skor kualifikasi, bagan laga, timestamps).
- Helper `generateCompetitionId()` (`cmp-YYYYMMDD-<8 hex>`).

#### [NEW] `flutter_app/lib/services/competition_engine.dart`
- `computeStandings(CompetitionEvent event)`: hitung total kena/poin, urutkan tertinggi → tie-break (poin/hits/rambahan terakhir/urutan peserta), lalu beri `seed` `#1..#N`.
- `resolveBracketSize(int requestedSize, int participantCount)`: validasi pangkat 2 (`2 / 4 / 8 / 16`).
- `generateKnockoutBracket(CompetitionEvent event, List<QualificationStanding> standings)`: seeding standar panahan (`Top 4`, `Top 8`, `Top 16`), propagasi `BYE` otomatis, serta routing pemenang/kalah Semifinal ke `Final` & `Perebutan Juara 3`.
- `evaluateSetSystemMatch(...)`: hitung poin set (`2/1/0`) hingga `6` poin set; deteksi `5–5` membutuhkan *shoot-off*.
- `evaluateSingleRoundMatch(...)`: bandingkan total kumulatif 1 rambahan; deteksi seri membutuhkan *shoot-off*.
- `saveQualificationRound(...)`: simpan/perbarui rambahan dan auto-`completed` pada format kumulatif.
- `applyMatchResult(...)`: terapkan hasil laga, majukan pemenang/kalah Semifinal, dan tandai `completed` otomatis.
- `computePodium(...)`: kembalikan Juara 1/2/3 untuk kedua format (termasuk fallback Juara 3 tunggal pada bagan 3 peserta dengan `BYE`).

---

### 3. Persistensi Offline

#### [MODIFY] `flutter_app/lib/services/storage_service.dart`
- Tambah `const String storageKeyCompetitions = 'keman_competitions_v1';`, `loadCompetitions()`, dan `saveCompetitions(List<CompetitionEvent>)` (JSON `{ schemaVersion: 1, updatedAt, competitions: [...] }`).
- Perbarui `loadActiveModule()` agar mengenali `'competitions'` → `AppModule.competitions`.

---

### 4. Antarmuka Modul `Pertandingan` (Mobile & Samsung DeX)

Semua widget mematuhi `package:material_ui/material_ui.dart`, `KemanPalette.of(context)` (Dark & Light), `palette.accentInk` di atas tombol kuningan, `Flexible`/`LayoutBuilder`/`Wrap` bebas *overflow* di `412×915` & `1280×800`, `Material` di sekitar `InkWell`/`ListTile`, `isExpanded: true` pada `DropdownButtonFormField`, dan `SnackBar(..., persist: false)`.

- **[NEW] `flutter_app/lib/screens/competition_create_wizard.dart`:** Wizard layar penuh 3 langkah (`1. Info` → `2. Format` → `3. Peserta`) dengan `Pemanah Baru` inline (`showArcherFormSheet`, tanpa toast yang menghalangi tombol submit) dan tanpa menampilkan Gmail.
- **[NEW] `flutter_app/lib/widgets/competition_score_sheets.dart`:** Bottom sheet input skor rambahan (`Hit/Miss` toggles & tombol cepat `0–10`) dan skor laga gugur (`Sistem Set` Set 1–5 + `5–5` shoot-off & `Total Kumulatif 1 Rambahan` + shoot-off).
- **[NEW] `flutter_app/lib/screens/competition_detail_screen.dart`:** `CompetitionDetailScreen` (mobile live `ValueListenableBuilder`, hapus menunggu konfirmasi dialog sebelum `pop`) & `CompetitionDetailView` (mobile segmented tabs; DeX 2 kolom kualifikasi + bagan gugur berdampingan, kartu podium).
- **[NEW] `flutter_app/lib/screens/pertandingan_screen.dart`:** Hub filter status (`Semua`, `Berlangsung`, `Akan Datang`, `Selesai`) di mobile & master-detail 2 kolom di Samsung DeX.

---

### 5. Integrasi Navigasi

- **[MODIFY] `flutter_app/lib/widgets/keman_navigation_drawer.dart`:** Tambah `competitionCount`, 3 kartu `MODUL` berurutan (`#1 Pemanah`, `#2 Panahan`, `#3 Pertandingan`), dan `NAVIGASI` kontekstual (`Daftar Acara` + `Pengaturan & Data` agar bebas overflow di lebar `280px`).
- **[MODIFY] `flutter_app/lib/screens/tracker_home_page.dart`:** Tambah `_competitionsNotifier`, handler CRUD & wizard, `IndexedStack` 3 anak, extended FAB `Key('create_competition_fab')` di mobile, destinasi ke-5 `Pertandingan` di `NavigationRail`, dan pintasan **`Ctrl+4`**.

---

### 6. Pengujian & Verifikasi

- **[MODIFY] `flutter_app/test/navigation_theme_test.dart`:** Assert urutan Drawer `Pemanah` < `Panahan` < `Pertandingan`.
- **[NEW] `flutter_app/test/pertandingan_module_test.dart`:** 6 unit test engine/model + 6 widget test (`412×915` Dark/Light & `1280×800` DeX Light, mencakup wizard 3 langkah + inline archer + zero Gmail, Kumulatif `Hit/Miss`, Gugur `Sistem Set` `5–5` shoot-off + Bronze + Podium + dialog hapus, serta Gugur `Total Kumulatif` + generate bracket + shoot-off + propagasi pemenang).

```bash
cd flutter_app
/opt/flutter/bin/flutter analyze --no-pub
/opt/flutter/bin/flutter test --no-pub
```

### Manual Verification (Samsung Galaxy S26+ & Samsung DeX)
1. Install `keman-tracker-v1.3.0-arm64-release.apk` di atas `v1.2.0`; pastikan data sesi & profil pemanah tetap utuh.
2. Buka `NavigationDrawer`: pastikan urutan **#1 `Pemanah`**, **#2 `Panahan`**, **#3 `Pertandingan`**.
3. Buat 1 acara **Hitungan Perkenaan Kumulatif** (3 pemanah, `Hit / Miss`) dan 1 acara **Kualifikasi + Gugur Head-to-Head** (5 pemanah → cek `BYE` otomatis) dengan **`Pemanah Baru`** inline; pastikan Gmail tidak muncul.
4. Uji **Input Skor Laga** baik mode **`Sistem Set`** (termasuk `5–5` shoot-off) maupun **`Total Kumulatif (1 Rambahan)`**, lalu pastikan Juara 1/2/3 & status **`Selesai`** tercatat otomatis.
5. Periksa tema **Gelap** & **Terang** pada S26+ (`412×915`) dan DeX (`1280×800`).
