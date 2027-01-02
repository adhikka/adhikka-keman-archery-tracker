# Use Case Diagrams & Use Case Stories — Keman Tracker

Dokumen ini memetakan **aktor**, **diagram alur utama (Mermaid)**, dan **cerita use case (`UC-01`–`UC-11`)** untuk **Keman Tracker** pada baseline:
- **Flutter Native Android (`feat/flutter-archery-tracker`):** `v1.3.1+7` (`id.adhikka.keman.tracker`, Samsung Galaxy S26+ & Samsung DeX)
- **Web MVP + Node.js/Docker AI Proxy (`feat/archery-tracker-mvp`):** Frontend ES Module + `POST /api/tracker-insight` (`API_ONLY=true` di container)

> Dokumen ini dipelihara bersama `AGENTS.md` dan `README.md` melalui skill **`/main-docs-sync`** setiap kali fitur, alur navigasi, kontrak data, atau batas keamanan berubah.

---

## 1. Daftar Aktor

| Aktor | Peran |
| :--- | :--- |
| **Pemanah (Galaxy S26+ / DeX / Web)** | Pengguna utama yang mengelola profil pemanah/busur, mencatat sesi latihan panahan tradisional, memantau riwayat/grafik, menyelenggarakan pertandingan panahan, mengatur tema/data, dan opsional meminta analisis AI. |
| **Penyimpanan Lokal** | `SharedPreferences` (Flutter: `keman_archery_tracker_v1`, `keman_ai_backend_url_v1`, `keman_theme_mode_v1`, `keman_hidden_dates_v1`, `keman_hide_timeline_rail_v1`, `keman_archers_v1`, `keman_active_archer_id_v1`, `keman_active_module_v1`, `keman_competitions_v1`) dan `localStorage` (Web). |
| **Backend Proxy (`/api/tracker-insight`)** | Server Node.js yang memvalidasi rate limit, `Content-Type`, ukuran `≤ 256 KB`, melakukan sanitasi ulang, dan menyimpan `GEMINI_API_KEY` di environment server. |
| **Gemini API** | Layanan AI eksternal yang hanya dipanggil oleh Backend Proxy menggunakan header `x-goog-api-key`. |
| **Maintainer / Antigravity Agent** | Mengelola rilis APK, menjaga isolasi 3 branch, memperbarui aturan/skill agen, dan menyinkronkan dokumentasi ke `main` via Pull Request. |
| **GitHub Actions CI & Releases** | Menjalankan `flutter analyze`, `flutter test`, build APK (`arm64-v8a` release & universal debug), dan publikasi tag `v<versi>-apk`. |

---

## 2. System Use Case Diagram

```mermaid
flowchart LR
    Archer(["Pemanah (Galaxy S26+ / DeX / Web)"])
    Maintainer(["Maintainer / Antigravity Agent"])
    LocalStore[("Penyimpanan Lokal (SharedPreferences / LocalStorage)")]
    BackendProxy(["Backend Proxy (/api/tracker-insight)"])
    GeminiAPI(["Gemini API"])
    GitHubCI(["GitHub Actions CI & Releases"])

    subgraph System["Keman Tracker (v1.3.1)"]
        subgraph Profiles["Profil Pemanah (Modul #1)"]
            UC10(["UC-10: Kelola Profil Pemanah & Busur Terstruktur"])
        end
        subgraph Logging["Pencatatan Latihan (Modul #2 Panahan)"]
            UC01(["UC-01: Catat Sesi & Skor A1..An"])
        end
        subgraph Competition["Pertandingan Panahan (Modul #3)"]
            UC11(["UC-11: Kelola Pertandingan (Kumulatif & Gugur Head-to-Head)"])
        end
        subgraph Review["Riwayat & Analisis Tren"]
            UC02(["UC-02: Timeline Harian, Lipat & Sembunyikan Riwayat"])
            UC03(["UC-03: Lihat Grafik Tren 7 Hari"])
        end
        subgraph AI["AI Insight (Aman)"]
            UC04(["UC-04: Minta AI Insight Tersanitasi"])
        end
        subgraph Data["Pengaturan & Manajemen Data"]
            UC05(["UC-05: Backup JSON & Export CSV"])
            UC06(["UC-06: Import & Muat Contoh CSV"])
            UC07(["UC-07: Reset Harian Berkonfirmasi"])
            UC08(["UC-08: Navigasi M3 & Tema 3-Arah"])
        end
        subgraph Release["Rilis & Dokumentasi"]
            UC09(["UC-09: Rilis APK & Sync Docs main"])
        end
    end

    Archer --> UC10
    Archer --> UC01
    Archer --> UC11
    Archer --> UC02
    Archer --> UC03
    Archer --> UC04
    Archer --> UC05
    Archer --> UC06
    Archer --> UC07
    Archer --> UC08

    UC10 --> LocalStore
    UC10 -.->|"Chip preset busur aktif"| UC01
    UC10 -.->|"Snapshot peserta tanpa Gmail"| UC11
    UC11 --> LocalStore
    UC01 --> LocalStore
    UC02 --> LocalStore
    UC03 --> LocalStore
    UC05 --> LocalStore
    UC06 --> LocalStore
    UC07 --> LocalStore
    UC08 --> LocalStore

    UC04 -->|"HTTPS CSV tersanitasi <= 256 KB"| BackendProxy
    BackendProxy -->|"Header x-goog-api-key"| GeminiAPI

    Maintainer --> UC09
    UC09 --> GitHubCI
```

---

## 3. AI Insight Zero-Secrets Sequence Diagram

```mermaid
sequenceDiagram
    actor Archer as Pemanah (S26+ / DeX / Web)
    participant App as Keman Tracker Client
    participant Proxy as Node.js Proxy (/api/tracker-insight)
    participant Gemini as Gemini API

    Archer->>App: Pilih rentang tanggal & ketuk "Analisis dengan AI"
    App->>App: Cegah double-submit, jalankan sanitizeTrackerCsv(), cek <= 256 KB
    App->>Proxy: POST /api/tracker-insight (HTTPS, JSON { csv, focus, dateFilter })
    Proxy->>Proxy: Cek rate limit per IP, Content-Type, <= 256 KB, sanitasi ulang
    alt AI_INSIGHT_MOCK=true
        Proxy-->>App: 200 OK { insight: "[MODE MOCK...]", model: "mock-local-v1" }
    else GEMINI_API_KEY tersedia di env server
        Proxy->>Gemini: Request dengan header x-goog-api-key (tanpa key di klien)
        Gemini-->>Proxy: Ringkasan evaluasi latihan
        Proxy-->>App: 200 OK { insight, model, redactedCount, generatedAt }
    else Rate limit / Upstream error / Timeout
        Proxy-->>App: 429 / 502 / 503 / 504 { error }
    end
    App-->>Archer: Tampilkan hasil AI Insight atau pesan error terstruktur
```

---

## 4. Use Case Stories (`UC-01`–`UC-11`)

### `UC-01` — Catat Sesi Panahan & Skor Per Anak Panah (`A1..An`)
- **Aktor:** Pemanah, Penyimpanan Lokal.
- **Prasyarat:** Aplikasi terbuka pada tab **Catat** (`Input Sesi Cepat`), tanpa kewajiban login backend.
- **Alur Utama:**
  1. Form memuat nilai default (`laminated Turkish bow / Allawn Archery`, `28"`, `thumb-draw`, `18 m`, `6` panah, tanggal hari ini WIB). Bila ada pemanah **`Aktif`** dari modul **`Pemanah`**, daftar busur terstrukturnya tampil sebagai chip cepat tepat di bawah kolom **`Busur`**.
  2. Mengetuk chip busur pemanah aktif mengisi **`Busur`** dengan `bow.name` (dan mengisi **`Draw Length`** otomatis bila `bow.drawLengthIn` tersedia). Pemanah juga dapat menyesuaikan parameter atau preset lainnya (`DL`, `jarak`, `jumlah anak panah` `1..36`).
  3. Pemanah mengisi setiap slot **`A1..An`** (`0–10` bulat) melalui grid numerik atau bar ketuk cepat (`10..0`).
  4. **Ketuk cepat** langsung memajukan fokus ke panah berikutnya; **keyboard** memajukan fokus pada `0`, `2–9`, `10`, dan menahan fokus pada `1` agar input `10` mulus.
  5. **`Total Skor`** dihitung otomatis (*read-only*, jumlah `A1..An`) dan **`Rata-rata`** ditampilkan dalam format `X,XX poin / panah`.
  6. Pemanah menambahkan `Catatan Rilis` (opsional); jika terdeteksi pola sensitif (IP/port, token, password, secret, `api_key`, atau alamat **email**), aplikasi menampilkan peringatan dini sebelum disimpan.
  7. Pemanah mengetuk **`Simpan Sesi`** (atau `Ctrl+Enter` / `Cmd+Enter`). Aplikasi menyamarkan pola sensitif (termasuk email → `[REDACTED_EMAIL]`), menyimpan ke penyimpanan lokal, mengosongkan `A1..An` & catatan, tetap berada di tab **Catat**, dan menampilkan `SnackBar` dengan aksi **`Lihat Riwayat`**.
- **Alternatif / Penanganan Error:**
  - Bila ada `A1..An` yang masih kosong, penyimpanan diblokir dan fokus diarahkan ke slot kosong pertama (`belum diisi: A<k>`).
  - Mengubah jumlah panah `n` mempertahankan skor awalan yang sudah diisi (*prefix preserved*).
  - Nilai `> 10`, negatif, atau nol di depan (`00`, `05`) ditolak oleh `ArrowScoreInputFormatter`.
- **Kriteria Penerimaan:** Data tersimpan lintas restart perangkat, teks sensitif sudah tersamarkan, dan `SnackBar` `"Lihat Riwayat"` langsung membuka tab **Riwayat**.

---

### `UC-02` — Timeline Harian, Lipat & Sembunyikan Riwayat Latihan
- **Aktor:** Pemanah, Penyimpanan Lokal.
- **Prasyarat:** Pemanah membuka tab **Riwayat** (melalui `NavigationBar`, `NavigationRail`, Drawer, atau `SnackBar` `"Lihat Riwayat"`).
- **Alur Utama:**
  1. Strip ringkasan KPI menampilkan `SESI`, `TOTAL PANAH`, `TOTAL SKOR`, dan `RATA-RATA / PANAH` sesuai filter aktif (`FilterChip`: `Hari Ini`, `7 Hari`, `Semua`, atau `Pilih Tanggal`).
  2. Di Flutter (`v1.1.1+4`), daftar riwayat dikelompokkan per tanggal dalam **Option 3 — Vertical Date Timeline** (kolom lingkaran tanggal + garis vertikal kuningan di sisi kiri) dengan **Header Ringkasan Harian** yang selalu tampil (tanggal Indonesia & jumlah sesi, busur/`bowSummary`, `DL`, teknik, jarak gabungan bila campuran, **`Total: X pts`**, dan **`Rata-rata: Y,Y / sesi`** beserta `/ panah`).
  3. Hanya tanggal terbaru yang terbuka secara default (tanggal lama terlipat); bilah utilitas menyediakan tombol **`Lipat Semua`** / **`Buka Semua`** serta tombol **`Tampilan`** (atau chip **`N tanggal disembunyikan · Kelola`**).
  4. Setiap kartu detail sesi anak (urutan terbaru di atas, bernomor kronologis `Sesi #N` hingga `#1` beserta jam WIB bila tersedia) menampilkan pill pembeda hanya untuk parameter setup campuran, **`Total Skor (pts)`**, **`Rata-rata: X,XX / panah`** (`session_avg_<entry_id>`), badge skor **`A1:x`** (terlipat otomatis bila `> 12` panah dengan **`+N lainnya`** / **`Ringkas`**), catatan rilis tersanitasi, `entry_id`, dan tombol **`Hapus`**.
  5. Pemanah dapat mengetuk ikon **sembunyikan (eye-off)** pada header tanggal untuk langsung menyembunyikan tanggal tersebut di tampilan `Riwayat Latihan` (tersimpan di `keman_hidden_dates_v1`). `SnackBar` mengambang dengan tombol **`Urungkan`** (`persist: false`) otomatis hilang setelah 4 detik agar tidak menghalangi tombol **`Simpan Sesi`** saat berpindah tab.
  6. Lembar **`Kelola Tampilan Tanggal`** memungkinkan pemanah memulihkan tanggal tersembunyi satu per satu / sekaligus (**`Tampilkan Semua Tanggal`**) serta mengaktifkan toggle **`Sembunyikan kolom tanggal di kiri`** (`keman_hide_timeline_rail_v1`).
- **Alternatif / Penanganan Error:**
  - Menyembunyikan tanggal **hanya memengaruhi tampilan `Riwayat Latihan`**; KPI strip, `Grafik Tren Latihan`, Backup JSON, dan Export CSV tetap menghitung seluruh data.
  - Menyimpan sesi baru pada tanggal yang tersembunyi atau memilih tanggal tersebut lewat **`Pilih Tanggal`** akan membuka (*auto-unhide*) tanggal itu secara otomatis.
  - Bila seluruh tanggal pada filter aktif disembunyikan, tampil empty state dengan aksi **`Tampilkan Semua Tanggal`**; bila filter memang kosong atau seluruh data kosong, tersedia empty state dan pintasan **`Muat Contoh CSV`**.
  - Di **Samsung DeX** (`≥ 900dp`), `Riwayat Latihan` tampil berdampingan dengan `Grafik Tren Latihan`.
- **Kriteria Penerimaan:** Urutan tanggal dan sesi selalu terbaru lebih dulu, status tanggal tersembunyi dan toggle kolom tanggal kiri bertahan lintas restart aplikasi, penghapusan langsung memperbarui KPI, grafik, dan penyimpanan lokal, serta tidak ada *overflow* pada viewport `412×915` maupun `1280×800`.

---

### `UC-03` — Analisis Grafik Tren Latihan (7 Hari)
- **Aktor:** Pemanah, Penyimpanan Lokal.
- **Prasyarat:** Pengguna berada pada tab **Riwayat**.
- **Alur Utama:**
  1. Kartu **`Grafik Tren Latihan`** tampil tepat di bawah **`Riwayat Latihan`** (mobile) atau di samping kanan (DeX).
  2. Grafik garis `CustomPainter` memplot `Total Skor (pts)` dalam jendela 7 hari UTC-safe yang berakhir pada tanggal **`Pilih Tanggal`** (default hari ini WIB).
  3. Pemanah mengetuk **`Pilih Tanggal`** untuk mengganti tanggal akhir rentang 7 hari.
  4. Pemanah mengetuk titik pada garis grafik untuk membaca detail (`dateWib`, `pts`, `avg/panah`, jumlah panah, jarak).
- **Alternatif / Penanganan Error:**
  - Rentang tanpa sesi menampilkan empty state yang jelas.
  - Sesi tunggal menampilkan garis referensi horizontal agar skala tetap terbaca.
- **Kriteria Penerimaan:** Hanya ada satu parameter kontrol (**`Pilih Tanggal`**), kontras garis dan area fill terbaca tajam pada mode **Gelap** maupun **Terang**.

---

### `UC-04` — Minta AI Insight Secara Aman (`POST /api/tracker-insight`)
- **Aktor:** Pemanah, Backend Proxy, Gemini API.
- **Prasyarat:** Ada minimal 1 sesi pada filter tanggal tab **AI Insight** dan URL backend **HTTPS** telah dikonfigurasi di **`Pengaturan & Data`** (atau `http://localhost` / `10.0.2.2` untuk uji lokal).
- **Alur Utama:**
  1. Tab **AI Insight** menampilkan banner wajib `"Pastikan catatan log sudah disanitasi sebelum diekspor."`, `FilterChip` rentang data independen, indikator ukuran payload (`... / 256 KB`), dan status host backend.
  2. Pemanah opsional mengetuk **`Atur URL`** untuk membuka **`Pengaturan & Data`**, mengisi **`Fokus Evaluasi`** (maks. 200 karakter), atau membuka **`Pratinjau CSV Tersanitasi`**.
  3. Pemanah mengetuk **`Analisis dengan AI`**. Klien mengunci tombol (anti *double-submit*), menjalankan `sanitizeTrackerCsv()` idempoten, memvalidasi batas `256 KB`, dan mengirim `POST /api/tracker-insight` (timeout `15s`).
  4. Backend Proxy memvalidasi rate limit, `Content-Type`, ukuran `≤ 256 KB`, menyamarkan ulang CSV (*zero-trust*), lalu meneruskan ke Gemini API (atau `mock-local-v1` bila `AI_INSIGHT_MOCK=true`).
  5. Klien menampilkan ringkasan insight beserta nama model, jumlah pola yang disamarkan, dan ukuran payload.
- **Alternatif / Penanganan Error:**
  - Selama request berjalan, tombol **`Batal`** muncul untuk membatalkan request; saat idle tombol tersembunyi.
  - Error `400`/`413`/`429` (`Retry-After`)/`502`/`503`/`504`, timeout, atau network error ditampilkan dalam kartu error terstruktur tanpa membocorkan kredensial.
  - URL non-HTTPS ke host publik ditolak di sisi klien.
- **Kriteria Penerimaan:** Tidak ada `GEMINI_API_KEY` di APK maupun kode frontend, dan semua payload wajib ber-`sanitized_flag=true`.

---

### `UC-05` — Backup JSON & Export CSV Tersanitasi
- **Aktor:** Pemanah, Penyimpanan Lokal.
- **Prasyarat:** Pemanah membuka **`Pengaturan & Data`** (melalui Drawer, footer `NavigationRail`, atau CTA `"Atur URL"`).
- **Alur Utama:**
  1. Banner sanitasi wajib tampil di bagian atas kartu **Data & Sanitasi**.
  2. Pemanah memilih **Cakupan Export CSV** independen (`Hari Ini`, `7 Hari`, `Semua` default, atau `Pilih Tanggal`) dan memeriksa jumlah sesi siap ekspor.
  3. **`Backup JSON`** mengekspor seluruh sesi tersanitasi (termasuk `arrowScores`) untuk cadangan penuh.
  4. **`Export CSV`** mengekspor sesi sesuai cakupan aktif ke skema 10 kolom RFC 4180 (`entry_id,date_wib,module,title,metric_name,metric_value,unit,status,sanitized_flag,notes`), memuat 4 baris ringkasan wajib ditambah `arrow_1..arrow_n` bila tersedia, serta dinetralkan dari *CSV formula injection*.
- **Alternatif / Penanganan Error:**
  - Bila tidak ada data pada cakupan ekspor, aplikasi menampilkan `SnackBar` peringatan dan tidak membuat file kosong.
- **Kriteria Penerimaan:** `sanitizeTrackerCsv()` idempoten (pemrosesan ulang menghasilkan `0` redaksi tambahan) dan membuka lembar *share/save* perangkat dengan lancar.

---

### `UC-06` — Import CSV & Muat Contoh CSV
- **Aktor:** Pemanah, Penyimpanan Lokal.
- **Prasyarat:** Pemanah memiliki file `.csv` 10 kolom (atau ingin mencoba data dummy aman bawaan aplikasi).
- **Alur Utama:**
  1. Di **`Pengaturan & Data`**, pemanah mengetuk **`Import CSV`** lalu memilih file, atau mengetuk **`Muat Contoh CSV`** (`assets/sample-archery-log.csv` — 3 sesi dummy aman).
  2. Parser membaca baris CSV, menyamarkan ulang pola sensitif, merekonstruksi `arrow_1..arrow_n` (pola `^(?:arrow_|a)(\d+)$`), dan melakukan *merge* berbasis `entry_id` (mencegah duplikasi).
  3. Ringkasan jumlah `+X baru, Y diperbarui` ditampilkan melalui `SnackBar` dan langsung tersimpan ke penyimpanan lokal.
- **Alternatif / Penanganan Error:**
  - Format CSV rusak atau header tidak sesuai memunculkan pesan `FormatException` tanpa menimpa data yang sudah ada.
  - CSV lama 4 baris tanpa `arrow_*` tetap diimpor mulus dengan `arrowScores: []`.
- **Kriteria Penerimaan:** Import berulang atas file yang sama tidak menggandakan sesi.

---

### `UC-07` — Reset Harian dengan Konfirmasi
- **Aktor:** Pemanah, Penyimpanan Lokal.
- **Prasyarat:** Pemanah berada di kartu **Data & Sanitasi** pada **`Pengaturan & Data`**.
- **Alur Utama:**
  1. Pemanah memeriksa atau mengganti tanggal target **Reset Harian** (default hari ini WIB, menampilkan jumlah sesi pada tanggal tersebut).
  2. Pemanah mengetuk **`Reset Harian`**.
  3. Aplikasi menampilkan dialog konfirmasi wajib **`Konfirmasi Reset Harian`** dengan jumlah catatan, tanggal target, dan pengingat backup.
  4. Pemanah memilih **`Ya, Hapus Log`** untuk menghapus sesi pada tanggal tersebut (atau **`Batal`** untuk membatalkan).
- **Alternatif / Penanganan Error:**
  - Jika jumlah catatan pada tanggal target `0`, dialog tidak dibuka dan aplikasi memberi tahu tidak ada catatan pada tanggal tersebut.
- **Kriteria Penerimaan:** Sesi pada tanggal lain tidak ikut terhapus dan perubahan tersimpan permanen.

---

### `UC-08` — Navigasi Hibrida Material Design 3 & Pengaturan Tema 3-Arah
- **Aktor:** Pemanah, Penyimpanan Lokal.
- **Prasyarat:** Aplikasi berjalan pada Galaxy S26+ (`< 900dp`) atau Samsung DeX (`≥ 900dp`).
- **Alur Utama:**
  1. Pada mobile, tombol menu `AppBar` membuka **`NavigationDrawer`** dengan 3 modul aktif berurutan (**#1 `Pemanah`**, **#2 `Panahan`**, **#3 `Pertandingan`**), navigasi kontekstual (`Daftar Pemanah`, `Catat`/`Riwayat`/`AI Insight`, atau `Daftar Acara`), **`Pengaturan & Data`**, versi `v1.3.1`, dan pemilih tema. Bottom **`NavigationBar`** (3 tab) hanya tampil saat modul **`Panahan`** aktif.
  2. Pada Samsung DeX (`≥ 900dp`), **`NavigationRail`** kiri memuat 5 destinasi (**`Pemanah`**, **`Catat`**, **`Riwayat`**, **`AI Insight`**, **`Pertandingan`**), dengan tata letak 2 kolom cerdas serta pintasan `Ctrl+0`, `Ctrl+1/2/3`, `Ctrl+4`, `Ctrl+,`, dan `Ctrl+Enter`.
  3. Perpindahan antar modul maupun tab menggunakan **`IndexedStack`** sehingga isian `A1..An` setengah jalan maupun request AI aktif tetap utuh; modul terakhir yang dibuka disimpan pada `keman_active_module_v1`.
  4. Pemanah memilih tema **`Gelap`** (Obsidian & Brass), **`Terang`** (Parchment & Deep Bronze), atau **`Sistem`** dari Drawer atau **`Pengaturan & Data`**; pilihan tersimpan pada kunci `keman_theme_mode_v1`.
- **Alternatif / Penanganan Error:**
  - Bila nilai tema atau modul di penyimpanan lokal hilang/tidak valid, aplikasi otomatis kembali ke default **`Gelap`** dan **`Panahan` (`Catat`)**.
- **Kriteria Penerimaan:** Tidak ada *overflow* pada viewport `412×915` maupun `1280×800` di mode **Gelap** dan **Terang**, dan warna status bar/navigation bar Android selalu kontras.

---

### `UC-09` — Rilis APK Otomatis & Sinkronisasi Dokumentasi `main`
- **Aktor:** Maintainer / Antigravity Agent, GitHub Actions CI & Releases.
- **Prasyarat:** Fitur/perbaikan telah lulus uji lokal pada `feat/flutter-archery-tracker` tanpa mencampur kode Web.
- **Alur Utama:**
  1. Menjalankan runbook **`/flutter-apk-release`**: menyinkronkan versi di `pubspec.yaml`, `app_navigation.dart`, dan `README.md`; menjalankan `/opt/flutter/bin/flutter analyze --no-pub` dan `flutter test --no-pub`; memverifikasi `git ls-tree --name-only HEAD`; lalu push ke `feat/flutter-archery-tracker`.
  2. GitHub Actions (`build-apk.yml`) menguji, membangun, dan mempublikasikan `keman-tracker-v<X.Y.Z>-arm64-release.apk` dan `keman-tracker-v<X.Y.Z>-debug.apk` ke tag **`v<X.Y.Z>-apk`**.
  3. Agen memverifikasi aset via `gh release view` dan memperbarui bookmark rilis serta `walkthrough.md`.
  4. Menjalankan runbook **`/main-docs-sync`**: membuat/memperbarui branch `docs/sync-main-*`, menyinkronkan `AGENTS.md`, `README.md`, `docs/use-cases.md`, dan arsip `docs/plans/*.md` (tanpa path lokal VM), memverifikasi `main` bebas source code, lalu membuka PR ke `main` untuk ditinjau/di-merge.
- **Alternatif / Penanganan Error:**
  - Push langsung ke `main` (`HTTP 403`) dan upload APK langsung ke `uploads.github.com` (`HTTP 401`) dihindari; gunakan PR dan GitHub Actions CI.
  - Perubahan hanya pada `.agents/` tidak memicu build APK ulang.
- **Kriteria Penerimaan:** Ketiga branch tetap bersih sesuai kontrak pemisahan, kedua APK terverifikasi di GitHub Releases, dan dokumentasi `main` selalu selaras.

---

### `UC-10` — Kelola Profil Pemanah & Busur Terstruktur (Offline-Only PII)
- **Aktor:** Pemanah, Penyimpanan Lokal.
- **Prasyarat:** Pemanah membuka modul **`Pemanah`** (urutan **#1** di `NavigationDrawer` atau `NavigationRail` Samsung DeX, atau pintasan `Ctrl+0`).
- **Alur Utama:**
  1. Layar menampilkan pencarian real-time (`Cari nama, Gmail, atau busur...`), ringkasan jumlah (`X Pemanah · Y Busur`), dan kartu pemanah (avatar monogram, **`Nama`**, badge **`Aktif`** / aksi **`Jadikan Aktif`**, Gmail tervalidasi, tombol **Edit**/**Hapus**, serta chip **`ArcherBow`** terstruktur).
  2. Pada mobile, pemanah mengetuk FAB **`+ Tambah Pemanah`** untuk membuka **`ArcherFormSheet`**; pada Samsung DeX (`≥ 900dp`), tersedia tampilan 2 kolom master-detail dengan editor busur *inline*.
  3. Pemanah mengisi **`Nama Pemanah *`**, **`Akun Gmail *`** (validasi *live* ketat domain `@gmail.com` tanpa spasi/`..` dan unik *case-insensitive*), serta menambahkan satu atau lebih busur terstruktur (**`Nama Busur *`**, opsional **`Berat Tarik (#)`** `1..200`, opsional **`Draw Length (")`** `10..45`, atau preset cepat **`+ Turkish Bow · 40# · 28"`**).
  4. Pemanah mengetuk **`Simpan Pemanah`**. Profil disimpan lokal di `keman_archers_v1` (Gmail dinormalisasi *lowercase*). Bila belum ada pemanah aktif, pemanah pertama otomatis menjadi **`Aktif`** (`keman_active_archer_id_v1`).
  5. Saat berpindah ke **`Panahan` → `Catat`**, busur milik pemanah **`Aktif`** otomatis tampil sebagai chip cepat di bawah field **`Busur`**; mengetuk chip mengisi **`Busur`** dan **`Draw Length`** (bila tersedia).
- **Alternatif / Penanganan Error:**
  - Alamat non-`@gmail.com`, format salah, atau Gmail duplikat ditolak dengan pesan error inline sebelum disimpan.
  - Menghapus pemanah wajib melewati dialog konfirmasi **`Hapus Pemanah?`** (tidak menghapus riwayat skor latihan); bila pemanah aktif dihapus, aplikasi otomatis memilih pemanah tersisa pertama atau mengosongkan pilihan.
  - Alamat Gmail **tidak pernah** dimasukkan ke CSV ekspor maupun dikirim ke `POST /api/tracker-insight`.
- **Kriteria Penerimaan:** CRUD profil & busur terstruktur bertahan lintas restart perangkat, validasi `@gmail.com` ketat & unik berfungsi akurat, preset busur pemanah aktif mengisi form `Catat`, dan tampilan bebas *overflow* pada `412×915` maupun `1280×800`.

---

### `UC-11` — Kelola Pertandingan Panahan (Kumulatif & Gugur Head-to-Head)
- **Aktor:** Pemanah / Panitia Lapangan, Penyimpanan Lokal.
- **Prasyarat:** Pemanah membuka modul **`Pertandingan`** (urutan **#3** di `NavigationDrawer` atau destinasi ke-5 di `NavigationRail` Samsung DeX, atau pintasan `Ctrl+4`).
- **Alur Utama:**
  1. Hub **`Pertandingan`** menampilkan filter chip status (**`Semua`**, **`Berlangsung`**, **`Akan Datang`**, **`Selesai`**), daftar kartu acara (progres atau Juara 1), dan empty state dengan tombol buat acara baru (pada Samsung DeX `≥ 900dp` tampil master-detail 2 kolom).
  2. Pengguna mengetuk FAB **`Buat Pertandingan`** (atau tombol **`Buat`** di DeX) untuk membuka wizard layar penuh 3 langkah:
     - **Langkah 1 (`Info Acara`):** mengisi `Nama Pertandingan *`, `Tanggal Acara *` (date picker WIB), dan `Lokasi Acara *`.
     - **Langkah 2 (`Format Pertandingan`):** memilih format **`Hitungan Perkenaan Kumulatif`** atau **`Kualifikasi + Gugur Head-to-Head`**, mode skor (**`Hit / Miss (1/0)`** atau **`Poin Target (0–10)`**), **`Jumlah Rambahan`** & **`Anak Panah per Rambahan`** dengan **rentang input bebas `1–500`** (kolom angka `digitsOnly` maks. 3 digit, tombol stepper `−`/`+`, chip preset cepat `[3, 5, 6, 7, 10]` & `[3, 5, 6, 12]`, serta ringkasan dinamis total panah/peserta), serta (khusus gugur) ukuran bagan (`Top 4`/`Top 8`/`Top 16`) dan aturan laga (**`Sistem Set (Target 6 Poin)`** default atau **`Total Kumulatif (1 Rambahan)`**).
     - **Langkah 3 (`Pilih Peserta`):** mencari dan memilih minimal **2** peserta dari modul **`Pemanah`** (beserta pemilihan busur per peserta lewat dropdown), atau mengetuk **`Pemanah Baru`** untuk menambah profil secara *inline* (`showArcherFormSheet`). **Alamat Gmail tidak pernah disalin, disimpan, atau ditampilkan di modul `Pertandingan`.**
  3. Di layar detail acara, pengguna mencatat skor kualifikasi/kumulatif rambahan demi rambahan melalui bottom sheet skalabel (hingga `500 × 500`):
     - Untuk `roundCount ≤ 12`, pilih rambahan via `ChoiceChip` `R1..Rn`; untuk `roundCount > 12`, gunakan stepper kompak **`◀ Rambahan [X] / N ▶`** + input lompat nomor dan status `Tersimpan`/`Belum diisi`.
     - Toggle **`Per-Panah` | `Total Langsung`** tersedia untuk semua ukuran (otomatis default **`Total Langsung`** saat `arrowsPerRound > 36`). Mode **`Per-Panah`** otomatis dipaginasi **24 panah per halaman** saat `> 24` panah. Mode **`Total Langsung`** menyimpan ringkasan kompak (`values: []`, `summaryHits`, `summaryPoints`, `arrowCountOverride`) untuk menjaga ukuran `SharedPreferences` tetap kecil (pada `Poin Target`, **`Total Skor 0–10N`** wajib + **`Jumlah Kena 0–N`** opsional untuk *tie-break*).
     - Mesin `CompetitionEngine` menghitung peringkat secara otomatis berbasis `r.arrowCount` beserta *tie-break* (poin/hits/rambahan terakhir/urutan peserta).
  4. **Menambahkan `Pemanah` Selama `Pertandingan` Belum Selesai (`v1.3.1+7`):** pada kartu **`Daftar Peserta (N)`** (tab **`Peserta`** mobile & panel kanan DeX untuk kedua format), selama `status != completed`, tombol **`Tambah Peserta`** membuka bottom sheet untuk memilih 1 atau lebih pemanah dari modul **`Pemanah`** yang belum terdaftar (pencarian nama/busur, dropdown busur, **nol Gmail**) atau membuat **`Pemanah Baru`** *inline*. Peserta baru otomatis masuk ke **`Daftar Peserta`** & **`Peringkat Kualifikasi`** (`0/N rambahan`) **tanpa menghapus bagan gugur yang sudah berjalan**; catatan informatif muncul bila bagan sudah aktif agar panitia dapat mengetuk **`Perbarui Bagan Gugur dari Kualifikasi`** bila ingin menyusun ulang bagan.
  5. Untuk format **Kumulatif**, acara otomatis berstatus **`Selesai`** dan menampilkan kartu **Podium (`Juara 1 / 2 / 3`)** begitu seluruh rambahan peserta lengkap.
  6. Untuk format **Kualifikasi + Gugur Head-to-Head**, pengguna mengetuk **`Buat Bagan Gugur dari Kualifikasi`** untuk menyusun seeding standar panahan, propagasi **`BYE`** otomatis (bila jumlah peserta bukan pangkat 2), dan slot **`Perebutan Juara 3`**. Skor tiap laga dimasukkan sesuai aturan acara (`Sistem Set` `2/1/0` → `6` dengan *shoot-off* saat `5–5`, atau `Total Kumulatif 1 Rambahan` dengan *shoot-off* saat seri). Pemenang/kalah Semifinal maju otomatis ke `Final` & `Perebutan Juara 3`, lalu status berubah ke **`Selesai`** dan Podium ditampilkan (termasuk fallback Juara 3 tunggal pada bagan 3 peserta dengan `BYE`).
  7. Data pertandingan tersimpan *offline-first* pada kunci `keman_competitions_v1`.
- **Alternatif / Penanganan Error:**
  - Kolom **`Jumlah Rambahan`** / **`Anak Panah per Rambahan`** yang kosong atau di luar **`1–500`** menampilkan error inline **`Masukkan angka 1–500.`** dan memblokir tombol **`Lanjut`** (tanpa auto-clamp mendadak saat mengetik).
  - Pada mode **`Total Langsung`** `Poin Target`, jika `Jumlah Kena` diisi tidak konsisten (`hits > totalPoints` atau `totalPoints > hits * 10`), penyimpanan ditolak dengan pesan error inline; jika dikosongkan, dihitung aman sebagai `ceil(totalPoints / 10)`.
  - Tombol **`Tambah Peserta`** otomatis disembunyikan saat pertandingan berstatus **`Selesai`**, dan `addCompetitionParticipants()` mencegah duplikasi `archerId` serta mengabaikan penambahan pada acara yang sudah selesai.
  - Jumlah peserta `< 2` atau nama/lokasi kosong memblokir kelanjutan langkah wizard.
  - Membuat ulang bagan saat sudah ada laga selesai meminta konfirmasi terlebih dahulu (`Buat Ulang Bagan?`).
  - Menghapus acara wajib melalui dialog konfirmasi **`Hapus Pertandingan?`** sebelum pop/hapus (`AlertDialog`) dan tidak menghapus profil pemanah maupun riwayat latihan.
  - Skor seri `5–5` (`Sistem Set`) atau total sama (`Total Kumulatif`) mewajibkan pemilihan pemenang **`Shoot-Off`** sebelum hasil laga dapat disimpan.
- **Kriteria Penerimaan:** Seluruh alur wizard 3 langkah (termasuk rentang bebas `1–500`), lembar skor skalabel `500 × 500`, penambahan peserta baru selama pertandingan belum selesai (dengan bagan tetap utuh dan tombol tersembunyi saat `Selesai`), serta bagan gugur `Sistem Set` maupun `Total Kumulatif` berjalan penuh secara offline dengan nol kemunculan `@gmail.com` pada UI maupun JSON `keman_competitions_v1`, dan bebas *overflow* pada `412×915` maupun `1280×800` di mode Gelap dan Terang.
