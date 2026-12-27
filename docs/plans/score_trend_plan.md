# Plan Archive — Grafik Tren Latihan (Line Chart)

> Diarsipkan pada branch `main` (`docs/plans/score_trend_plan.md`) setelah implementasi selesai di branch `feat/flutter-archery-tracker` (commit `0b9094b`).

## Keputusan yang Disetujui
1. **Target platform:** **Flutter only (`flutter_app/`)** — tidak mengubah file Web (`public/`, `server/`).
2. **Perilaku parameter tunggal `"Pilih Tanggal"`:** Menampilkan **tren 7 hari yang berakhir pada tanggal terpilih** (`[selectedDate - 6 hari, selectedDate]`, urutan kronologis; default: hari ini WIB).
3. **Metrik sumbu Y:** **Total Skor (`pts`)**, dengan readout interaktif saat titik diketuk (`dateWib`, `totalScore pts`, `avg/panah`, `arrowCount`, `distanceM`).
4. **Pendekatan teknis:** Zero new external dependencies — menggunakan `CustomPainter` bawaan Flutter agar tetap sejalan dengan `AGENTS.md`.
5. **Commit & CI:** Di-commit dan di-push ke `feat/flutter-archery-tracker` untuk memicu build APK otomatis di GitHub Actions.

## Penempatan & Komponen
- Posisi kartu: `Summary Strip` → **`Riwayat Latihan`** → **`Grafik Tren Latihan`** → `AI Insight (Aman)` (baik layout portrait Galaxy S26+ maupun DeX `≥ 900dp`).
- File baru/diubah di `feat/flutter-archery-tracker`:
  - `flutter_app/lib/widgets/score_trend_card.dart` — helper murni (`computeWindowStartDateWib`, `buildTrendPoints`, `computeTrendYAxisMax`) dan widget `ScoreTrendCard` (`_ScoreTrendPainter`).
  - `flutter_app/lib/screens/tracker_home_page.dart` — state `_trendDateWib` terpisah dari filter `Riwayat Latihan`.
  - `flutter_app/test/score_trend_card_test.dart` & `flutter_app/test/widget_test.dart` — uji unit & widget (`412×915` dan `1280×800`).

## Hasil Verifikasi
- `flutter analyze`: **0 issue**.
- `flutter test`: **16/16 lulus**.
- GitHub Actions run `51991807985`: **success** (`8m12s`), APK terbaru tersedia di release tag `v1.0.0-apk`.
