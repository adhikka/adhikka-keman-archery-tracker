# Keman Tracker — Flutter Native Android

Branch **`feat/flutter-archery-tracker`** khusus memuat source code aplikasi mobile **Flutter/Dart native Android** (`flutter_app/`), workflow CI build APK (`.github/workflows/build-apk.yml`), serta aturan & skill agen (`.agents/`).

- **Application / Package ID:** `id.adhikka.keman.tracker`
- **Target perangkat:** Samsung Galaxy S26 Plus (`NavigationBar` bawah + `NavigationDrawer`) & Samsung DeX (`≥ 900dp` `NavigationRail` + layout 2 kolom + pintasan `Ctrl+0`, `Ctrl+1/2/3`, `Ctrl+4`, `Ctrl+,`, `Ctrl+Enter`)
- **Rilis APK otomatis:** https://github.com/adhikka/adhikka-keman-archery-tracker/releases/tag/v1.3.1-apk

## Fitur Utama

- **Material Design 3 & Navigasi Hibrida (Opsi C) — 3 Modul Aktif:**
  - **#1 `Pemanah` (Archers):** kelola profil pemanah secara *offline-first* (`Nama`, akun **`@gmail.com`** valid & unik *case-insensitive*, dan daftar busur terstruktur `ArcherBow` dengan `Nama Busur *`, opsional `Berat Tarik (#)`, dan opsional `Draw Length (")`). Mendukung pencarian real-time, dialog konfirmasi hapus, master-detail di Samsung DeX, serta penandaan pemanah **`Aktif`** untuk menampilkan chip preset busur cepat di tab **`Catat`**.
  - **#2 `Panahan`:** 3 tab utama yang menjaga state (`IndexedStack`): **Catat**, **Riwayat**, dan **AI Insight**.
  - **#3 `Pertandingan` (Competition Archery):** wizard 3 langkah (`Info Acara` → `Format` → `Pilih Peserta` dengan pintasan `Pemanah Baru` *inline*), input angka bebas **`1–500`** untuk **`Jumlah Rambahan`** & **`Anak Panah per Rambahan`** (stepper `−`/`+`, preset cepat, validasi inline `Masukkan angka 1–500.`) lengkap dengan lembar skor skalabel (**`Total Langsung`** otomatis saat `> 36` panah, **`Per-Panah`** berhalaman 24 panah/halaman saat `> 24` panah, stepper lompat rambahan saat `> 12` rambahan), 2 format (**`Hitungan Perkenaan Kumulatif`** & **`Kualifikasi + Gugur Head-to-Head`**), mode skor **`Hit / Miss (1/0)`** atau **`Poin Target (0–10)`**, aturan laga gugur **`Sistem Set (Target 6 Poin)`** (default) atau **`Total Kumulatif (1 Rambahan)`** lengkap dengan *shoot-off*, *seeding* otomatis & `BYE`, penambahan peserta baru ke **`Daftar Peserta`** selama pertandingan belum **`Selesai`** (pilih dari modul `Pemanah` atau *inline* `Pemanah Baru`, tanpa menghapus bagan berjalan), serta **`Perebutan Juara 3`** & podium tanpa menampilkan Gmail peserta.
  - **Navigation Drawer** menampilkan urutan **#1 `Pemanah`**, **#2 `Panahan`**, **#3 `Pertandingan`**, navigasi kontekstual, **Pengaturan & Data**, dan pemilih tema cepat. Modul terakhir yang dibuka dipulihkan otomatis saat aplikasi dibuka ulang.
  - Halaman **Pengaturan & Data** terdedikasi untuk **Tema (`Gelap` / `Terang` / `Sistem`)**, **URL Backend AI**, **Backup JSON**, **Export/Import CSV** (cakupan ekspor independen), **Muat Contoh CSV**, dan **Reset Harian** dengan dialog konfirmasi.
- Form input cepat default panahan tradisional (`laminated Turkish bow / Allawn Archery`, `28"`, `thumb-draw`, jarak, jumlah anak panah `1–36`, input skor per anak panah `A1..An` bernilai `0–10` dengan tombol ketuk cepat & auto-advance, kalkulasi otomatis `Total Skor` & `Rata-rata`, chip preset busur dari pemanah aktif, serta catatan rilis dengan deteksi dini pola sensitif & email).
- Penyimpanan lokal persisten (`shared_preferences`: `keman_archery_tracker_v1`, `keman_ai_backend_url_v1`, `keman_theme_mode_v1`, `keman_hidden_dates_v1`, `keman_hide_timeline_rail_v1`, `keman_archers_v1`, `keman_active_archer_id_v1`, `keman_active_module_v1`, dan `keman_competitions_v1`).
- Banner pengingat sanitasi wajib: `"Pastikan catatan log sudah disanitasi sebelum diekspor."`
- **Privasi Gmail (Offline-Only PII):** alamat Gmail di modul `Pemanah` tidak pernah masuk CSV latihan, papan `Pertandingan`, maupun dikirim ke `/api/tracker-insight`, dan `sanitizeText()` menyamarkan pola email pada catatan menjadi `[REDACTED_EMAIL]`.
- **Riwayat Latihan (Option 3 — Vertical Date Timeline):**
  - Pengelompokan harian dengan garis & lingkaran tanggal di sisi kiri, header ringkas (tanggal, busur, `DL`, teknik, jarak, total poin, rata-rata/sesi & `/panah`), lipat/buka per hari (`Lipat Semua` / `Buka Semua`), sembunyikan tanggal persisten dengan `Urungkan` (khusus tampilan Riwayat; KPI, grafik, dan ekspor tetap utuh), serta lembar **`Kelola Tampilan Tanggal`** untuk memulihkan tanggal dan toggle kolom tanggal kiri.
  - Setiap kartu detail sesi menampilkan `Sesi #N`, jam WIB (bila tersedia), pill pembeda saat setup campuran, **`Total Skor (pts)`**, **`Rata-rata: X,XX / panah`**, badge `A1:x` (terlipat bila > 12 panah), catatan, dan tombol `Hapus`.
- **Grafik Tren Latihan** (line chart `CustomPainter` tanpa dependensi eksternal, di bawah `Riwayat Latihan` pada mobile & berdampingan pada DeX, parameter tunggal **`Pilih Tanggal`** untuk tren 7 hari).
- **AI Insight (Aman):** opsional melalui URL backend **HTTPS** (wajib tanpa menanam `GEMINI_API_KEY` di dalam APK; filter tanggal independen, batas payload 256 KB, anti double-submit, timeout, dan penanganan `429`/`5xx`/network error).

## Pengujian & Build Lokal

```bash
cd flutter_app

# Analisis statis & pengujian unit/widget
flutter analyze
flutter test

# Build APK khusus arsitektur Samsung Galaxy S26+ (arm64-v8a)
flutter build apk --release --split-per-abi --target-platform android-arm64
```

## Branch Terkait

- **[`main`](https://github.com/adhikka/adhikka-keman-archery-tracker/tree/main):** `AGENTS.md`, `docs/use-cases.md`, arsip rencana (`docs/plans/`), dan konfigurasi bersama.
- **[`feat/archery-tracker-mvp`](https://github.com/adhikka/adhikka-keman-archery-tracker/tree/feat/archery-tracker-mvp):** platform **Web** (frontend + backend Node.js `POST /api/tracker-insight`).
