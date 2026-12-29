# Plan Archive — Input Skor Per Anak Panah (`A1..An`) & Bump `v1.0.1`

> Diarsipkan pada branch `main` (`docs/plans/per_arrow_scoring_plan.md`) setelah implementasi selesai di branch `feat/flutter-archery-tracker` (commit `b6b1c84`).

## Keputusan yang Disetujui
1. **Target platform:** **Flutter native Android only (`feat/flutter-archery-tracker`)** — `feat/archery-tracker-mvp` tidak diubah.
2. **Versi aplikasi:** `1.0.1+2` (`versionName = 1.0.1`, `versionCode = 2`) untuk upgrade *in-place* di Galaxy S26+ tanpa menghapus riwayat lokal. Workflow `.github/workflows/build-apk.yml` mengekstrak `APP_VERSION` dari `pubspec.yaml` untuk merilis tag **`v1.0.1-apk`**.
3. **Rentang & jumlah anak panah:** `1..36` panah/sesi (preset `3, 6, 12, 18, 30, 36`); setiap panah bernilai bulat `0–10`.
4. **Pengalaman input (`A1..An`):**
   - Slot `A1..An` dimulai kosong dan direset setelah `Simpan Sesi` / `Reset Form`.
   - Grid numerik responsif + tombol ketuk cepat `10..0` dengan *smart auto-advance* (menahan fokus pada `1` agar mengetik `10` tetap mulus).
   - `Total Skor` bersifat *read-only* (jumlah otomatis `A1..An`), `Rata-rata` dihitung otomatis (`Total Skor / n`), dan semua `A1..An` wajib terisi sebelum disimpan.
5. **Persistensi & kompatibilitas:**
   - Field opsional `arrowScores` di JSON `SharedPreferences` & Backup JSON.
   - Ekspor CSV mempertahankan 4 baris ringkasan wajib dan menambahkan baris `arrow_1..arrow_n` (`unit: pts`). Import CSV tetap kompatibel dengan log lama 4-baris seperti `sample-archery-log.csv`.
   - Kartu `Riwayat Latihan` menampilkan badge `A1:x` yang otomatis terlipat bila `> 12` panah.

## Hasil Verifikasi
- `flutter analyze --no-pub`: **0 issue**.
- `flutter test --no-pub`: **22/22 lulus**.
- GitHub Actions run `52593323340` dipicu untuk membangun dan menerbitkan **`v1.0.1-apk`**.
