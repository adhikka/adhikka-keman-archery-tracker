# Keman Tracker — Flutter Native Android

Branch **`feat/flutter-archery-tracker`** khusus memuat source code aplikasi mobile **Flutter/Dart native Android** (`flutter_app/`) dan workflow CI build APK (`.github/workflows/build-apk.yml`).

- **Application / Package ID:** `id.adhikka.keman.tracker`
- **Target perangkat:** Samsung Galaxy S26 Plus (portrait dark mode) & Samsung DeX (`≥ 900dp` 2 kolom + pintasan `Ctrl+Enter`)
- **Rilis APK otomatis:** https://github.com/adhikka/adhikka-keman-archery-tracker/releases/tag/v1.0.1-apk

## Fitur Utama

- Form input cepat default panahan tradisional (`laminated Turkish bow / Allawn Archery`, `28"`, `thumb-draw`, jarak, jumlah anak panah `1–36`, input skor per anak panah `A1..An` bernilai `0–10` dengan tombol ketuk cepat & auto-advance, kalkulasi otomatis `Total Skor` & `Rata-rata`, serta catatan rilis dengan deteksi dini pola sensitif).
- Penyimpanan lokal persisten (`shared_preferences`, kunci `keman_archery_tracker_v1`) + **Reset Harian** dengan dialog konfirmasi.
- Banner pengingat sanitasi: `"Pastikan catatan log sudah disanitasi sebelum diekspor."`
- **Riwayat Latihan** dengan filter tanggal, **Backup JSON**, **Export/Import CSV** (skema 10 kolom & `sanitizeTrackerCsv()` idempoten), dan **Muat Contoh CSV** (`flutter_app/assets/sample-archery-log.csv`).
- **Grafik Tren Latihan** (line chart `CustomPainter` tanpa dependensi eksternal, di bawah `Riwayat Latihan`, parameter tunggal **`Pilih Tanggal`** untuk tren 7 hari).
- **AI Insight (Aman):** opsional melalui URL backend **HTTPS** (wajib tanpa menanam `GEMINI_API_KEY` di dalam APK; batas payload 256 KB, anti double-submit, timeout, dan penanganan `429`/`5xx`/network error).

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

- **[`main`](https://github.com/adhikka/adhikka-keman-archery-tracker/tree/main):** `AGENTS.md`, arsip rencana (`docs/plans/`), dan konfigurasi bersama.
- **[`feat/archery-tracker-mvp`](https://github.com/adhikka/adhikka-keman-archery-tracker/tree/feat/archery-tracker-mvp):** platform **Web** (frontend + backend Node.js `POST /api/tracker-insight`).
