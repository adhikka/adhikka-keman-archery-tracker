# Implementation Plan — Rentang `1–500` Rambahan/Panah & Tambah Peserta Saat `Pertandingan` Berjalan (`v1.3.1+7`)

## Goal Description

Menggabungkan dua penyempurnaan modul **`Pertandingan`** (#3) ke dalam rilis Flutter Android **`v1.3.1+7`** (`v1.3.1-apk`) pada branch `feat/flutter-archery-tracker` dan menyinkronkan dokumentasi utama ke `main`:

1. **Input angka bebas `1–500` untuk `Jumlah Rambahan` & `Anak Panah per Rambahan`** pada Langkah 2 Wizard (*"Mode Skor & Rambahan"*) lengkap dengan stepper `−`/`+`, chip preset cepat, validasi inline `Masukkan angka 1–500.`, serta lembar **`Input Skor`** skalabel hingga `500 × 500`.
2. **Menambahkan **`Pemanah`** baru ke **`Pertandingan`** selama pertandingan belum selesai (`status != completed`)**, tanpa menghapus bagan gugur yang sedang berjalan dan tanpa menampilkan alamat Gmail.

```mermaid
flowchart TD
    Wizard["Wizard Step 2 (1-500 Rambahan & Panah)"] -->|"Validasi inline 1-500"| Event["CompetitionEvent (roundCount 1-500, arrowsPerRound 1-500)"]
    Event --> ScoreSheet["showQualificationRoundSheet (Stepper >12, Total Langsung >36, Per-Panah 24/hal)"]
    Detail["CompetitionDetailView (status != completed)"] --> AddBtn["Tombol Tambah Peserta (Daftar Peserta)"]
    AddBtn --> AddSheet["showAddCompetitionParticipantsSheet (Picker Pemanah + Inline Pemanah Baru, nol Gmail)"]
    AddSheet --> Engine["addCompetitionParticipants (Deduplikasi & Pertahankan Bagan Berjalan)"]
    Engine --> Event
```

---

## Ringkasan Keputusan Desain

1. **Rentang `1–500` (`Rambahan` & `Anak Panah per Rambahan`):**
   - Kontrol wizard Langkah 2 memakai kolom angka bebas (`digitsOnly`, maks. 3 digit) + tombol stepper `−`/`+` + chip preset cepat di bawahnya (`[3, 5, 6, 7, 10]` & `[3, 5, 6, 12]`), serta ringkasan dinamis `Rentang 1–500 · Total: X panah / peserta`.
   - Bila kosong atau di luar `1–500`, tampil pesan error inline **`Masukkan angka 1–500.`** dan tombol **`Lanjut`** diblokir (tanpa auto-clamp saat mengetik).
   - Lembar **`Input Skor`** tetap ringan hingga `500 × 500`:
     - `roundCount > 12`: stepper kompak `◀ Rambahan [X] / N ▶` + input lompat nomor + badge `Tersimpan`/`Belum diisi`.
     - Toggle **`Per-Panah` | `Total Langsung`** tersedia untuk semua ukuran (default **`Total Langsung`** saat `arrowsPerRound > 36`).
     - Mode **`Per-Panah`** saat `arrowsPerRound > 24`: paginasi **24 panah per halaman** dengan auto-pindah halaman saat ketuk skor `0–10`.
     - Mode **`Total Langsung`**: `Hit/Miss` (`Jumlah Kena 0–N`) dan `Poin Target (0–10)` (`Total Skor 0–10N` wajib + `Jumlah Kena 0–N` opsional dengan validasi konsistensi `hits <= totalPoints <= hits * 10` dan estimasi otomatis `ceil(totalPoints / 10)` jika kosong), disimpan ringkas (`values: []`, `summaryHits`, `summaryPoints`, `arrowCountOverride`).
2. **Tambah Peserta Saat Pertandingan Belum Selesai (`v1.3.1+7`):**
   - Pada kartu **`Daftar Peserta (N)`** di layar detail pertandingan (tab **`Peserta`** mobile & panel kanan **Samsung DeX** untuk kedua format), tampil tombol **`Tambah Peserta`** selama `event.status != CompetitionStatus.completed`. Saat status **`Selesai`**, tombol otomatis disembunyikan.
   - Modal bottom sheet **`Tambah Peserta`** hanya menampilkan pemanah dari modul `Pemanah` yang belum terdaftar (pencarian nama/busur, multi-select, dropdown busur `isExpanded: true`, **nol Gmail**) serta tombol *inline* **`Pemanah Baru`** (`showArcherFormSheet`).
   - Pada format **`Kualifikasi + Gugur Head-to-Head`**, peserta baru langsung masuk ke **`Daftar Peserta`** dan **`Peringkat Kualifikasi`** (`0/N rambahan`) **tanpa menghapus bagan gugur yang sudah berjalan**, disertai catatan informatif agar panitia dapat mengetuk **`Perbarui Bagan Gugur dari Kualifikasi`** bila ingin menyusun ulang bagan.
   - Tidak ada tombol hapus peserta agar skor yang sudah berjalan aman dari penghapusan tidak sengaja.

---

## Ringkasan File yang Berubah (`feat/flutter-archery-tracker`)

- `flutter_app/pubspec.yaml` & `flutter_app/lib/models/app_navigation.dart` — bump ke **`1.3.1+7`**.
- `flutter_app/lib/models/competition.dart` — konstanta `min/maxCompetitionRounds = 1..500`, `min/maxCompetitionArrowsPerRound = 1..500`, dan field ringkas opsional `QualificationRoundScore` (`summaryHits`, `summaryPoints`, `arrowCountOverride`, `isSummaryEntry`, `arrowCount`).
- `flutter_app/lib/services/competition_engine.dart` — `computeStandings()` berbasis `r.arrowCount` dan helper murni `addCompetitionParticipants()`.
- `flutter_app/lib/screens/competition_create_wizard.dart` — `_NumericRangeField` + validasi `1–500` di Langkah 2.
- `flutter_app/lib/widgets/competition_score_sheets.dart` — stepper lompat rambahan, toggle `Per-Panah` / `Total Langsung`, paginasi 24 panah/hal, dan penyimpanan ringkas.
- `flutter_app/lib/widgets/add_competition_participants_sheet.dart` *(new)* — bottom sheet multi-select tambah peserta & `Pemanah Baru` inline (nol Gmail).
- `flutter_app/lib/screens/competition_detail_screen.dart`, `flutter_app/lib/screens/pertandingan_screen.dart`, `flutter_app/lib/screens/tracker_home_page.dart` — integrasi tombol **`Tambah Peserta`**, catatan bagan berjalan, dan seksi **`Daftar Peserta`** di Samsung DeX.
- `flutter_app/test/pertandingan_module_test.dart` — unit test & widget test `412×915` Dark/Light dan `1280×800` DeX.
- `README.md` — pembaruan tautan rilis ke `v1.3.1-apk` dan ringkasan fitur.

---

## Verification Plan

```bash
cd flutter_app
/opt/flutter/bin/flutter analyze --no-pub
/opt/flutter/bin/flutter test --no-pub
```

- Verifikasi manual di Samsung Galaxy S26+ & Samsung DeX (`v1.3.1-apk`):
  1. Uji input bebas `1–500` (tolak `""`, `0`, `501`; terima `150 × 250` dan `500 × 500`), stepper `−`/`+`, dan preset chip pada Wizard Langkah 2.
  2. Uji **`Input Skor`** untuk `> 12` rambahan & `> 36` panah (`Total Langsung` otomatis & switch ke `Per-Panah` berhalaman).
  3. Buka acara **`Berlangsung`** → tab **`Peserta`** → **`Tambah Peserta`** → pilih pemanah tersisa / buat **`Pemanah Baru`** inline → pastikan Gmail tidak tampil, bagan berjalan tetap utuh dengan catatan pembaruan, dan peserta baru tampil di **`Kualifikasi`**.
  4. Buka acara **`Selesai`** → pastikan tombol **`Tambah Peserta`** tidak tampil.
