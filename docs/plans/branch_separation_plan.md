# Plan Archive — 3-Branch Platform Separation

> Diarsipkan pada branch `main` (`docs/plans/branch_separation_plan.md`).

## Tujuan
Memisahkan repositori `adhikka/adhikka-keman-archery-tracker` menjadi 3 branch dengan tanggung jawab tunggal:

1. **`main`** — Hanya `AGENTS.md`, `README.md`, `docs/plans/*.md`, `.env.example`, dan `.gitignore`.
2. **`feat/archery-tracker-mvp`** — Hanya platform **Web** (frontend `public/` + backend Node.js `server/`, `data/`, `test/`, `package.json`, `.env.example`, `.gitignore`, `README.md`).
3. **`feat/flutter-archery-tracker`** — Hanya platform **Flutter mobile app** (`flutter_app/`, `.github/workflows/build-apk.yml`, `.gitignore`, `README.md` ringkas khusus Flutter).

## Keputusan yang Disetujui
1. **Struktur Flutter:** Tetap pertahankan subfolder `flutter_app/` agar CI `.github/workflows/build-apk.yml` tidak perlu diubah dan tidak memicu rebuild yang tidak perlu.
2. **Strategi Git:** Menggunakan *forward commit* standar (`git rm` + `git commit` + `git push`) tanpa *force-push* / rewrite history sehingga tag rilis `v1.0.0-apk` dan riwayat CI tetap aman.
3. **Arsip rencana di `main`:** Menyimpan `docs/plans/score_trend_plan.md` dan `docs/plans/branch_separation_plan.md`.
4. **README di `feat/flutter-archery-tracker`:** Diganti dengan `README.md` ringkas khusus Flutter yang menautkan ke `main` dan `feat/archery-tracker-mvp`.
5. **Push:** Ketiga branch langsung di-push ke `origin` setelah verifikasi lokal lulus.
