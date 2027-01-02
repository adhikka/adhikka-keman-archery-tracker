# Keman Tracker — Panahan Tradisional

Repositori ini dipisahkan menjadi **tiga branch** agar dokumentasi, platform Web (frontend + backend), dan aplikasi mobile Flutter Android tetap rapi dan tidak saling bercampur.

## Struktur Branch

| Branch | Tanggung Jawab | Isi Utama |
| :--- | :--- | :--- |
| **[`main`](https://github.com/adhikka/adhikka-keman-archery-tracker/tree/main)** | Kontrak agen, dokumentasi, arsip rencana, dan konfigurasi bersama | `AGENTS.md`, `README.md`, `docs/use-cases.md`, `docs/plans/*.md`, `.agents/`, `.env.example`, `.gitignore` |
| **[`feat/archery-tracker-mvp`](https://github.com/adhikka/adhikka-keman-archery-tracker/tree/feat/archery-tracker-mvp)** | Platform **Web** (Frontend + Backend Node.js) | `public/`, `server/`, `data/`, `test/`, `package.json` |
| **[`feat/flutter-archery-tracker`](https://github.com/adhikka/adhikka-keman-archery-tracker/tree/feat/flutter-archery-tracker)** | Aplikasi **Flutter native Android** (`id.adhikka.keman.tracker`) | `flutter_app/`, `.github/workflows/build-apk.yml`, `.agents/` |

## Rilis APK Android (Samsung Galaxy S26+)

Unduh APK hasil build otomatis GitHub Actions di halaman Releases:
- https://github.com/adhikka/adhikka-keman-archery-tracker/releases/tag/v1.3.1-apk

## Dokumen Utama di `main`

- [`AGENTS.md`](AGENTS.md) — kontrak spesifikasi, skema CSV 10 kolom, aturan keamanan & sanitasi, serta alur kerja agen.
- [`docs/use-cases.md`](docs/use-cases.md) — diagram use case sistem, diagram sekuens AI Insight (*zero-secrets*), dan cerita use case (`UC-01`–`UC-11`).
- [`docs/plans/pertandingan_v131_enhancements_plan.md`](docs/plans/pertandingan_v131_enhancements_plan.md) — rencana rentang input bebas **`1–500`** (`Rambahan` & `Anak Panah`), lembar skor skalabel (`Total Langsung` & `Per-Panah` berhalaman), penambahan **`Pemanah`** selama **`Pertandingan`** belum selesai, & rilis `v1.3.1`.
- [`docs/plans/pertandingan_module_plan.md`](docs/plans/pertandingan_module_plan.md) — rencana modul **`Pertandingan`** (#3 di `NavigationDrawer` & `NavigationRail`), wizard 3 langkah, format Kumulatif & Kualifikasi + Gugur Head-to-Head (`Sistem Set` / `Total Kumulatif`), & rilis `v1.3.0`.
- [`docs/plans/pemanah_module_plan.md`](docs/plans/pemanah_module_plan.md) — rencana modul **`Pemanah`** (#1 di `NavigationDrawer` & `NavigationRail`), validasi `@gmail.com` ketat & unik, busur terstruktur `ArcherBow`, integrasi preset `Catat`, & rilis `v1.2.0`.
- [`docs/plans/riwayat_daily_timeline_plan.md`](docs/plans/riwayat_daily_timeline_plan.md) — rencana pengelompokan timeline harian `Riwayat` (Opsi 3), lipat/buka, sembunyikan tanggal + `Urungkan`, rata-rata per sesi, & rilis `v1.1.1`.
- [`docs/plans/m3_hybrid_navigation_plan.md`](docs/plans/m3_hybrid_navigation_plan.md) — rencana adaptasi Material Design 3, navigasi hibrida Opsi C (`NavigationBar`/`NavigationRail` + `NavigationDrawer`), `Pengaturan & Data`, tema 3-arah, & rilis `v1.1.0`.
- [`docs/plans/per_arrow_scoring_plan.md`](docs/plans/per_arrow_scoring_plan.md) — rencana implementasi skor per anak panah `A1..An` & rilis `v1.0.1`.
- [`docs/plans/score_trend_plan.md`](docs/plans/score_trend_plan.md) — rencana implementasi `Grafik Tren Latihan` (line chart Flutter).
- [`docs/plans/branch_separation_plan.md`](docs/plans/branch_separation_plan.md) — rencana pemisahan 3 branch repositori.
- [`.env.example`](.env.example) — template variabel environment server (tanpa nilai rahasia).

> **Keamanan:** Jangan pernah menyimpan `GEMINI_API_KEY`, token, password, atau data pribadi di repositori Git maupun di dalam APK.
