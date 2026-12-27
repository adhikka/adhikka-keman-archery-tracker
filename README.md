# Keman Tracker — Panahan Tradisional (MVP)

Fondasi awal aplikasi web tracker panahan tradisional berdesain **mobile-first dark mode** (nyaman digunakan di **Samsung Galaxy S26 Plus** maupun mode desktop **Samsung DeX**), dilengkapi sanitasi CSV otomatis, persistensi LocalStorage, backup JSON, serta contoh route backend Node.js yang aman untuk integrasi AI Insight.

> **Keamanan:** Tidak ada API key, kredensial, host internal, IP, maupun data pribadi di dalam repositori ini. Atur `GEMINI_API_KEY` hanya melalui environment variable server saat menjalankan fitur AI.

## Struktur Proyek

```text
archery-tracker/
├── .dockerignore                   # Eksklusi file lokal/rahasia dari build context Docker
├── .env.example                    # Template environment variable (tanpa nilai rahasia)
├── Dockerfile                      # Image produksi Node.js 22 Alpine (API_ONLY=true, port 8080)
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
│   ├── index.mjs                   # Server Node.js ESM (mode full/API_ONLY, health check, shutdown aman)
│   └── tracker-insight-route.mjs   # Route POST /api/tracker-insight (256 KB, rate limit, mock, GEMINI_API_KEY)
└── test/
    ├── csv-sanitizer.test.mjs
    ├── ai-client.test.mjs
    ├── tracker-insight-route.test.mjs
    └── server.test.mjs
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

## Deploy Container (HTTPS untuk Aplikasi Mobile Flutter)

Branch ini menyertakan [`Dockerfile`](Dockerfile) (`node:22-alpine`, user non-root, port `8080`, `API_ONLY=true`, `TRUST_PROXY=true`, `RATE_LIMIT_MAX=15`, `RATE_LIMIT_WINDOW_MS=60000`).

> **Catatan APK Flutter:** Aplikasi Android (`v1.0.0-apk`) sudah membundle `assets/sample-archery-log.csv` secara lokal sehingga `API_ONLY=true` tidak memengaruhi fitur offline. Jika ingin menghosting Web UI juga di container yang sama, set `API_ONLY=false`.

### Variabel Environment Utama

| Variabel | Default Lokal | Default Docker | Fungsi |
| :--- | :--- | :--- | :--- |
| `HOST` | `127.0.0.1` | `0.0.0.0` | Alamat bind HTTP server |
| `PORT` | `3000` | `8080` | Port server (otomatis mengikuti `PORT` dari platform cloud) |
| `API_ONLY` | `false` | `true` | Jika `true`, hanya melayani `/api/health` & `POST /api/tracker-insight` (`/` → `404`) |
| `AI_INSIGHT_MOCK` | `false` | `false` | Jika `true`, mengembalikan `200 OK` mock summary (`model: "mock-local-v1"`) dan **selalu mengesampingkan `GEMINI_API_KEY`** hingga dihapus/`false` |
| `TRUST_PROXY` | `false` | `true` | Percaya header `Fly-Client-IP` / `X-Forwarded-For` untuk rate limiting per IP |
| `RATE_LIMIT_MAX` | `15` | `15` | Maks. request per IP per jendela waktu (`0` = nonaktif) |
| `RATE_LIMIT_WINDOW_MS` | `60000` | `60000` | Durasi jendela rate limit dalam milidetik |
| `GEMINI_API_KEY` | *(kosong)* | *(kosong)* | Secret server untuk Gemini API (dikirim via header `x-goog-api-key`) |
| `GEMINI_MODEL` | `gemini-2.5-flash` | `gemini-2.5-flash` | Opsional override model Gemini |

### Pilihan Deploy Cepat

1. **Google Cloud Run**
   ```bash
   # Tahap 1: uji konektivitas mobile dulu dengan mock mode
   gcloud run deploy keman-tracker-api --source . --region asia-southeast2 --allow-unauthenticated --set-env-vars AI_INSIGHT_MOCK=true

   # Tahap 2: aktifkan Gemini asli (hapus mock, simpan key via env/Secret Manager)
   gcloud run services update keman-tracker-api --region asia-southeast2 --remove-env-vars AI_INSIGHT_MOCK --set-env-vars GEMINI_API_KEY=ISI_DI_SECRET_MANAGER
   ```
2. **Railway**
   - Hubungkan repo `adhikka/adhikka-keman-archery-tracker` branch `feat/archery-tracker-mvp` (Railway mendeteksi `Dockerfile` otomatis).
   - Set variabel `AI_INSIGHT_MOCK=true` untuk tes konektivitas awal; setelah terverifikasi, hapus `AI_INSIGHT_MOCK` dan isi `GEMINI_API_KEY` di tab Variables.
3. **Fly.io**
   ```bash
   fly launch --no-deploy
   fly secrets set AI_INSIGHT_MOCK=true
   fly deploy

   # Beralih ke Gemini asli
   fly secrets unset AI_INSIGHT_MOCK
   fly secrets set GEMINI_API_KEY=ISI_KEY_ANDA
   ```
4. **VPS (Docker + Reverse Proxy HTTPS Caddy/Nginx)**
   ```bash
   docker build -t keman-tracker-api .
   docker run -d --name keman-tracker-api --restart unless-stopped \
     -p 127.0.0.1:8080:8080 \
     -e AI_INSIGHT_MOCK=true \
     keman-tracker-api
   ```
   Arahkan reverse proxy HTTPS (mis. Caddy: `api.domain-anda.id { reverse_proxy 127.0.0.1:8080 }`) ke port `8080`. Saat siap memakai Gemini asli, jalankan ulang container tanpa `AI_INSIGHT_MOCK` dan tambahkan `-e GEMINI_API_KEY=...` (atau `--env-file .env`).

### Menghubungkan APK Samsung Galaxy S26+

1. Buka aplikasi **Keman Tracker** (`v1.0.0-apk`, tidak perlu rebuild APK).
2. Di kartu **AI Insight (Aman)**, masukkan URL HTTPS hasil deploy (mis. `https://api.domain-anda.id`) ke kolom **URL Backend AI**.
3. Ketuk **Analisis dengan AI** — saat `AI_INSIGHT_MOCK=true`, aplikasi menampilkan respons `200 OK` berawalan `[MODE MOCK — AI_INSIGHT_MOCK=true]` beserta ringkasan sesi tersanitasi.
4. Setelah konektivitas terbukti lancar, matikan `AI_INSIGHT_MOCK` dan aktifkan `GEMINI_API_KEY` di server.

## Branch Terkait

- **`main`:** `AGENTS.md`, arsip rencana (`docs/plans/`), dan konfigurasi bersama.
- **`feat/flutter-archery-tracker`:** aplikasi mobile **Flutter native Android** (`id.adhikka.keman.tracker`).

