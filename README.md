# Keman Tracker — Panahan Tradisional (MVP)

Fondasi awal aplikasi web tracker panahan tradisional berdesain **mobile-first dark mode** (nyaman digunakan di **Samsung Galaxy S26 Plus** maupun mode desktop **Samsung DeX**), dilengkapi sanitasi CSV otomatis, persistensi LocalStorage, backup JSON, serta contoh route backend Node.js yang aman untuk integrasi AI Insight.

> **Keamanan:** Tidak ada API key, kredensial, host internal, IP, maupun data pribadi di dalam repositori ini. Atur `GEMINI_API_KEY` hanya melalui environment variable server saat menjalankan fitur AI.

## Struktur Proyek

```text
archery-tracker/
├── .env.example                    # Template environment variable (tanpa nilai rahasia)
├── data/
│   └── sample-archery-log.csv      # 1 set data dummy CSV aman (tanpa host/IP/kredensial)
├── public/
│   ├── index.html                  # UI mobile-first dark mode (banner pengingat sanitasi)
│   ├── styles.css                  # Tema obsidian hangat & tata letak responsif S26+/DeX
│   └── js/
│       ├── app.js                  # Controller form, LocalStorage, filter, export/import, modal reset
│       ├── csv-sanitizer.js        # Skema CSV 10 kolom, parser/serializer RFC 4180, sanitizeTrackerCsv()
│       ├── ai-client.js            # requestTrackerInsight() dengan timeout, anti double-submit, error 429/5xx
│       └── storage.js              # Wrapper LocalStorage berversi
├── server/
│   ├── index.mjs                   # Server lokal Node.js tanpa dependensi eksternal
│   └── tracker-insight-route.mjs   # Route POST /api/tracker-insight (batas 256 KB, GEMINI_API_KEY)
└── test/
    ├── csv-sanitizer.test.mjs
    ├── ai-client.test.mjs
    └── tracker-insight-route.test.mjs
```

## Fitur Utama

1. **Form Input Cepat (Default Panahan Tradisional)**
   - Busur: `laminated Turkish bow / Allawn Archery`
   - Draw length: `28"` (dengan tombol cepat `26"`–`30"`)
   - Teknik: `thumb-draw`
   - Jarak (`m`), jumlah anak panah (stepper `−`/`+` + chip cepat), total skor (hitung rata-rata per panah langsung), catatan rilis dengan deteksi dini pola sensitif.
   - Pintasan keyboard DeX: `Ctrl+Enter` / `Cmd+Enter` untuk menyimpan sesi.
2. **Riwayat, Filter, Backup & Reset Harian**
   - Tersimpan otomatis di `localStorage` (`keman_archery_tracker_v1`).
   - Filter cepat: `Hari Ini`, `7 Hari`, `Semua`, dan pemilih tanggal spesifik.
   - Tombol **Reset Harian** menggunakan modal konfirmasi `<dialog>`.
   - **Backup JSON**, **Export CSV** (tersanitasi), **Import CSV** (validasi header & deduplikasi per `entry_id`), serta **Muat Contoh CSV**.
   - Banner pengingat selalu tampil: `"Pastikan catatan log sudah disanitasi sebelum diekspor."`
3. **Skema CSV 10 Kolom & `sanitizeTrackerCsv()`**
   - Kolom: `entry_id,date_wib,module,title,metric_name,metric_value,unit,status,sanitized_flag,notes`
   - Menyamarkan pola IPv4/IPv6 (+ port), `host:port`, kredensial URL, `Bearer`/`Basic`, `api_key`, `token`, `password`, `secret`, token terkenal (`AIza...`, `sk-...`, `ghp_...`, JWT), dan blok private key sebelum diekspor atau dikirim.
   - Memaksa `sanitized_flag` menjadi `true` dan menetralkan potensi formula injection.
4. **Integrasi AI Insight Aman**
   - `requestTrackerInsight()` mengirim ke `POST /api/tracker-insight` dengan sanitasi ulang di klien, `AbortController` timeout, pencegahan double-submit, batas payload 256 KB, serta penanganan `429`, `5xx`, timeout, dan network error.
   - Backend membaca `process.env.GEMINI_API_KEY`, mengirim API key lewat header `x-goog-api-key` (bukan query string), menolak payload > 256 KB (`413`), dan menyamarkan ulang CSV di server sebelum diteruskan.

## Menjalankan Secara Lokal

Prasyarat: **Node.js 20+** (tanpa perlu `npm install` karena tidak memakai dependensi eksternal).

```bash
# 1. Jalankan pengujian otomatis
npm test

# 2. Jalankan server lokal (tanpa AI key pun UI, CSV, dan sanitasi berjalan penuh)
npm start
# Buka http://127.0.0.1:3000

# 3. (Opsional) Aktifkan AI Insight dengan environment variable
GEMINI_API_KEY="isi_key_anda_di_environment_lokal" npm start
```

Atau salin `.env.example` menjadi `.env` (sudah masuk `.gitignore`) dan jalankan dengan loader env bawaan Node.js:

```bash
cp .env.example .env
# Edit .env dan isi GEMINI_API_KEY
node --env-file=.env server/index.mjs
```

## Versi Flutter Native Android (`flutter_app/`)

Pada branch **`feat/flutter-archery-tracker`**, aplikasi tersedia dalam bentuk **Flutter/Dart native penuh** dengan:

- **Application / Package ID:** `id.adhikka.keman.tracker`
- **Label Aplikasi:** `Keman Tracker` (ikon adaptif vektor busur kuningan)
- **Kompatibilitas penuh** dengan skema CSV 10 kolom, Backup JSON, `assets/sample-archery-log.csv`, dan backend Node.js `POST /api/tracker-insight`.
- **Keamanan:** Tidak menyimpan `GEMINI_API_KEY` di dalam APK; `android:allowBackup="false"`; endpoint AI remote wajib HTTPS (`http://` hanya untuk localhost/emulator).
- **Fitur Android:** Penyimpanan lokal via `shared_preferences`, Export CSV & Backup JSON via Share Sheet (`share_plus`), Import CSV via SAF picker (`file_picker`), serta tampilan adaptif **Galaxy S26 Plus** (portrait) dan **Samsung DeX** (`≥ 900dp` 2 kolom + pintasan `Ctrl+Enter`).

### Pengujian & Build APK

```bash
cd flutter_app

# Analisis statis & pengujian unit/widget
flutter analyze
flutter test

# Build debug APK (siap di-install / sideload ke Galaxy S26+)
flutter build apk --debug
# Output: flutter_app/build/app/outputs/flutter-apk/app-debug.apk
```

