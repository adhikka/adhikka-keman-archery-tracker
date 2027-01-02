# AGENTS.md — Keman Tracker (Panahan Tradisional) & `/api/tracker-insight`

Dokumen ini adalah kontrak spesifikasi utama (*single source of truth*) untuk semua sesi **Google Antigravity (Remote Agents)** dan kontributor manusia. Repositori ini menggunakan **pemisahan 3 branch dengan tanggung jawab tunggal**. Baca seluruh aturan ini sebelum merencanakan (`/plan`) atau mengubah kode.

## 0. Peta Pemisahan Branch (Wajib Dipatuhi)

| Branch | Tanggung Jawab | Isi Utama |
| :--- | :--- | :--- |
| **`main`** | Dokumentasi, kontrak agen, arsip rencana, dan konfigurasi bersama | `AGENTS.md`, `README.md`, `docs/use-cases.md`, `docs/plans/*.md`, `.agents/`, `.env.example`, `.gitignore` |
| **`feat/archery-tracker-mvp`** | Platform **Web** (frontend + backend Node.js + Docker) saja | `public/`, `server/`, `data/`, `test/`, `Dockerfile`, `.dockerignore`, `package.json`, `.agents/`, `.env.example`, `.gitignore`, `README.md` |
| **`feat/flutter-archery-tracker`** | Platform **Flutter native Android** saja | `flutter_app/`, `.github/workflows/build-apk.yml`, `.agents/`, `.gitignore`, `README.md` |

> **Aturan branch:** Jangan mencampur kode Web ke `feat/flutter-archery-tracker`, jangan mencampur kode Flutter ke `feat/archery-tracker-mvp`, dan jangan menyimpan source code platform di `main`.

## 1. Tujuan & Struktur Proyek
Membangun aplikasi *offline-first* **Keman Tracker** untuk mencatat sesi latihan panahan tradisional, grafik tren skor, Backup JSON, Export/Import CSV tersanitasi, serta integrasi opsional *endpoint backend proxy* `POST /api/tracker-insight` yang terhubung ke Gemini API secara aman.

Struktur kode per branch:
- **Web Frontend (`feat/archery-tracker-mvp`, zero-dependency ES Module):**
  - `public/index.html`, `public/styles.css`, `public/js/app.js`
  - `public/js/csv-sanitizer.js` — skema CSV 10 kolom, parser/serializer RFC 4180, `sanitizeText()`, `sanitizeTrackerCsv()`, `exportEntriesToSanitizedCsv()`, `importCsvToEntries()`
  - `public/js/ai-client.js` — `requestTrackerInsight()`, `createTrackerInsightClient()`, timeout `AbortController`, anti *double-submit*
  - `public/js/storage.js` — persistensi `localStorage` (`keman_archery_tracker_v1`)
- **Backend Node.js & Container (`feat/archery-tracker-mvp`, zero-dependency ESM):**
  - `server/index.mjs` — server statis/API (`API_ONLY=false` default lokal, `API_ONLY=true` default Docker), `/api/health` (`{ ok, mode, mockEnabled, aiConfigured }`), `/sample-archery-log.csv`, mount `POST /api/tracker-insight`, graceful `SIGTERM`/`SIGINT` shutdown
  - `server/tracker-insight-route.mjs` — handler `handleTrackerInsightRequest()`, `createRateLimiter()`, `extractClientIp()`, `buildMockInsight()`
  - `Dockerfile`, `.dockerignore` — image produksi `node:22-alpine` non-root (`HOST=0.0.0.0`, `PORT=8080`, `API_ONLY=true`, `TRUST_PROXY=true`, `RATE_LIMIT_MAX=15`, `RATE_LIMIT_WINDOW_MS=60000`)
- **Aplikasi Flutter Native Android (`feat/flutter-archery-tracker`, `flutter_app/`):**
  - Package / Application ID: `id.adhikka.keman.tracker` (`version: 1.3.1+7`, `minSdk=24`, `targetSdk=36`, `compileSdk=36`, `android:allowBackup="false"`)
  - Arsitektur **Material Design 3 & Navigasi Hibrida (Opsi C) — 3 Modul (`Pemanah` #1, `Panahan` #2, `Pertandingan` #3)**:
    - `lib/models/app_navigation.dart` (`AppModule`: `archers`/`Pemanah` #1, `archery`/`Panahan` #2, `competitions`/`Pertandingan` #3, `TrackerTab`, `DateFilterMode`, helper `filterSessionsByDate()`), `lib/models/archer_profile.dart` (`ArcherBow` terstruktur, `ArcherProfile`, `validateGmailAddress()` ketat & unik), `lib/models/archery_session.dart`, `lib/models/competition.dart` (`min/maxCompetitionRounds = 1..500`, `min/maxCompetitionArrowsPerRound = 1..500`, `CompetitionFormat`, `CompetitionScoringMode`, `KnockoutMatchRule`, `CompetitionStatus`, `CompetitionParticipant` tanpa Gmail, `QualificationRoundScore` dengan penyimpanan ringkas opsional `summaryHits`/`summaryPoints`/`arrowCountOverride`, `QualificationStanding`, `KnockoutSetScore`, `KnockoutMatch`, `CompetitionPodium`, `CompetitionEvent`), `lib/models/daily_history_group.dart` (formatter tanggal WIB/jam WIB Indonesia murni Dart & `groupSessionsByDay()`)
    - `lib/services/csv_sanitizer.dart` (termasuk redaksi email PII `[REDACTED_EMAIL]`), `lib/services/competition_engine.dart` (murni Dart: `computeStandings()` berbasis `r.arrowCount`, `resolveBracketSize()`, `generateKnockoutBracket()` dengan seeding & auto-`BYE` + `Perebutan Juara 3`, `evaluateSetSystemMatch()`, `evaluateSingleRoundMatch()`, `saveQualificationRound()`, `applyMatchResult()`, `computePodium()`, `addCompetitionParticipants()` tanpa duplikasi & tanpa menghapus bagan berjalan selama status belum `completed`), `lib/services/storage_service.dart` (`shared_preferences`: `keman_archery_tracker_v1`, `keman_ai_backend_url_v1`, `keman_theme_mode_v1`, `keman_hidden_dates_v1`, `keman_hide_timeline_rail_v1`, `keman_archers_v1`, `keman_active_archer_id_v1`, `keman_active_module_v1`, `keman_competitions_v1`), `lib/services/ai_insight_client.dart`, `lib/services/file_transfer_service.dart` (`share_plus` & `file_picker`)
    - `lib/theme/keman_theme.dart` (`KemanPalette` `ThemeExtension` untuk tema Dark Obsidian & Brass, Light Warm Parchment & Deep Bronze, serta tema komponen M3 penuh)
    - `lib/screens/pemanah_screen.dart` (daftar pemanah mobile + pencarian + FAB & master-detail 2 kolom DeX dengan editor busur inline), `lib/screens/pertandingan_screen.dart` (hub filter status mobile + master-detail 2 kolom DeX untuk modul #3 `Pertandingan`), `lib/screens/competition_create_wizard.dart` (wizard layar penuh 3 langkah: Info Acara → Format & Rules [`Hit/Miss` vs `0–10`, `Sistem Set` vs `Total Kumulatif`, input bebas **`1–500`** untuk **`Jumlah Rambahan`** & **`Anak Panah per Rambahan`** dengan stepper `−`/`+`, preset cepat, validasi inline `Masukkan angka 1–500.`] → Pilih Peserta + inline `Pemanah Baru`, tanpa Gmail), `lib/screens/competition_detail_screen.dart` (klasemen/kualifikasi, bagan gugur head-to-head + `Perebutan Juara 3`, podium, **`Daftar Peserta`** dengan tombol **`Tambah Peserta`** selama belum **`Selesai`** beserta catatan pembaruan bagan berjalan, & tampilan berdampingan di DeX), `lib/screens/tracker_home_page.dart` (`IndexedStack` 3 modul + `NavigationBar` mobile / `NavigationRail` 5 destinasi DeX + `KemanNavigationDrawer` + state `hiddenDates`/`hideTimelineRail`/`archers`/`competitions`/`activeArcherId`/`activeModule`, SnackBar `Urungkan` `persist: false`, & auto-unhide), `lib/screens/tabs/catat_tab.dart` (chip preset busur terstruktur dari pemanah aktif), `lib/screens/tabs/riwayat_tab.dart` (timeline harian Opsi 3, lipat/buka, sembunyikan tanggal & `Kelola Tampilan Tanggal`), `lib/screens/tabs/ai_insight_tab.dart`, `lib/screens/settings_data_page.dart` (tema 3-arah, URL Backend AI, Backup JSON, Export/Import CSV cakupan independen, Muat Contoh CSV, Reset Harian, metadata aplikasi)
    - `lib/widgets/archer_form_sheet.dart` (modal bottom sheet M3 validasi Gmail live & editor `ArcherBow` terstruktur), `lib/widgets/add_competition_participants_sheet.dart` (modal bottom sheet multi-select tambah `Pemanah` yang belum terdaftar + pencarian nama/busur + pilihan busur + inline `Pemanah Baru`, nol Gmail), `lib/widgets/competition_score_sheets.dart` (bottom sheet skor rambahan skalabel `500 × 500`: stepper lompat rambahan `> 12`, toggle `Per-Panah` [paginasi 24 panah/hal saat `> 24`] vs `Total Langsung` [default `> 36`, `Hit/Miss` atau `Total Skor` + `Jumlah Kena` opsional], & skor laga gugur `Sistem Set` / `Total Kumulatif` + *shoot-off*), `lib/widgets/bow_mark.dart`, `lib/widgets/arrow_scores_input.dart` (input skor per anak panah `A1..An`, `0–10`, ketuk cepat + auto-advance cerdas), `lib/widgets/daily_history_timeline.dart` (`DailyTimelineGroupCard`, `TimelineSessionDetailCard` dengan `Rata-rata: X,XX / panah`, & `ManageHiddenDatesSheet`), `lib/widgets/score_trend_card.dart` (line chart `"Grafik Tren Latihan"` 7 hari dengan kontrol tunggal `"Pilih Tanggal"`, di bawah `"Riwayat Latihan"` di mobile & berdampingan di DeX), `lib/widgets/keman_common_widgets.dart`, `lib/widgets/keman_navigation_drawer.dart` (tappable switcher #1 `Pemanah`, #2 `Panahan`, #3 `Pertandingan` + navigasi kontekstual `Daftar Acara` / `Daftar Pemanah` / tab latihan)
  - Asset data contoh: `flutter_app/assets/sample-archery-log.csv`
  - **Aturan agen terlingkup (`.agents/rules/`):** `flutter-conventions.md` (`glob`: `flutter_app/**/*.dart, flutter_app/pubspec.yaml`), `flutter-ui-design-workflow.md` (`model_decision`), `repo-branch-and-security.md` (`model_decision`)
  - **Skill agen (`.agents/skills/`):** `flutter-apk-release` (`/flutter-apk-release`), `main-docs-sync` (`/main-docs-sync`)
- **Data Contoh & CI:**
  - `data/sample-archery-log.csv` (`feat/archery-tracker-mvp`) & `flutter_app/assets/sample-archery-log.csv` (`feat/flutter-archery-tracker`) — 3 sesi dummy aman tanpa host, IP, kredensial, atau log internal
  - `.github/workflows/build-apk.yml` (`feat/flutter-archery-tracker`) — CI GitHub Actions untuk `flutter analyze`, `flutter test`, build `arm64-v8a` release APK & universal debug APK, serta publikasi dinamis berdasarkan `pubspec.yaml` ke GitHub Releases (`v1.3.1-apk`)
- **Pengujian:**
  - Web & Backend (`feat/archery-tracker-mvp`): `test/csv-sanitizer.test.mjs`, `test/ai-client.test.mjs`, `test/tracker-insight-route.test.mjs`, `test/server.test.mjs`
  - Flutter/Dart (`feat/flutter-archery-tracker`): `flutter_app/test/csv_sanitizer_test.dart`, `flutter_app/test/ai_insight_client_test.dart`, `flutter_app/test/arrow_scores_input_test.dart`, `flutter_app/test/daily_history_timeline_test.dart`, `flutter_app/test/pemanah_module_test.dart`, `flutter_app/test/pertandingan_module_test.dart`, `flutter_app/test/score_trend_card_test.dart`, `flutter_app/test/navigation_theme_test.dart`, `flutter_app/test/widget_test.dart`

## 2. Target Perangkat & Prinsip UX
- **Mobile-first:** Samsung Galaxy S26 Plus (`412×915` portrait, default *dark mode* obsidian hangat `#11110f`/`#191815` dengan aksen kuningan `#d4a259`; Flutter juga mendukung tema *Light* perkamen hangat `#f7f3eb` & *System* yang tersimpan di `keman_theme_mode_v1`, tombol *tap target* besar untuk pemakaian satu tangan).
- **Desktop/Wide:** Responsif untuk Samsung DeX (layout 2 kolom: `≥ 960px` di Web, `≥ 900dp` di Flutter dengan `NavigationRail` kiri 5 destinasi) dengan pintasan keyboard `Ctrl+Enter` / `Cmd+Enter` (simpan sesi di `Catat`), serta `Ctrl+0` (`Pemanah`), `Ctrl+1/2/3` (`Panahan`), `Ctrl+4` (`Pertandingan`), & `Ctrl+,` di Flutter.
- **Offline-first:** Data disimpan lokal di `localStorage` (Web) dan `shared_preferences` (Flutter) menggunakan kunci `keman_archery_tracker_v1` (plus `keman_archers_v1`, `keman_competitions_v1`, `keman_active_archer_id_v1`, `keman_active_module_v1` di Flutter — Gmail adalah **PII offline-only** dan tidak pernah disimpan/ditampilkan pada papan `Pertandingan`), tanpa wajib login *backend*.
- **Banner Wajib:** Tampilkan pengingat di area ekspor/AI: `"Pastikan catatan log sudah disanitasi sebelum diekspor."`
- **Reset Harian:** Wajib menggunakan dialog konfirmasi (`<dialog>` di Web, `AlertDialog` di Flutter pada `Pengaturan & Data`) sebelum menghapus log tanggal target.

## 3. Spesifikasi Domain Panahan (Default)
- **Busur default:** `laminated Turkish bow / Allawn Archery`
- **Draw length default:** `28"` (preset cepat: `26"`, `27"`, `28"`, `29"`, `30"`)
- **Teknik default:** `thumb-draw` (pilihan: `thumb-draw`, `Mediterranean`, `Slavic`, `pinch-draw`)
- **Jarak preset (m):** `10`, `18`, `25`, `30`, `50` (default input `18`)
- **Jumlah anak panah:**
  - Web (`feat/archery-tracker-mvp`): preset `3`, `6`, `12`, `18`, `30` (default input `6`, stepper `−`/`+`, input `totalScore` manual).
  - Flutter (`feat/flutter-archery-tracker`): preset `3`, `6`, `12`, `18`, `30`, `36` (default `6`, batas `1..36` panah/sesi), diikuti input wajib skor per anak panah **`A1..An`** (`0–10` bulat, tombol ketuk cepat `10..0` & auto-advance cerdas yang menahan fokus pada `1` untuk input `10`). **`Total Skor`** bersifat *read-only* (jumlah otomatis `A1..An`) dan **`Rata-rata`** dihitung otomatis (`Total Skor / n`).
- **Input sesi minimal:** `busur` (`bow`), `draw length` (`drawLength`), `teknik` (`technique`), `tanggal WIB` (`dateWib`), `jarak (m)` (`distanceM`), `jumlah anak panah` (`arrowCount`), `skor per panah` (`arrowScores` opsional/legacy di JSON & CSV; wajib di form Flutter), `total skor` (`totalScore`), `catatan rilis` (`notes`).

## 4. Kontrak Skema Data CSV (Wajib)
Semua proses *export*, *import*, pratinjau payload, dan pengiriman ke `/api/tracker-insight` wajib menggunakan urutan 10 kolom ini:

```csv
entry_id,date_wib,module,title,metric_name,metric_value,unit,status,sanitized_flag,notes
```

- `entry_id`: String unik (format generator saat ini: `arc-YYYYMMDD-<8 hex/random>`, contoh di data dummy: `arc-20261220-d001`). Cegah duplikasi saat *import* CSV dengan *merge* per `entry_id`.
- `date_wib`: Tanggal ISO `YYYY-MM-DD` (zona waktu WIB / `Asia/Jakarta` UTC+7).
- `module`: Nilai default MVP saat ini adalah `traditional_archery`.
- `title`: Format `<bow> | <technique>` (contoh: `laminated Turkish bow / Allawn Archery | thumb-draw`).
- **Representasi multi-baris per sesi (4 baris ringkasan wajib agar *round-trip* lossless):**
  - `metric_name=total_score`, `unit=pts` (menyimpan `notes` tersanitasi)
  - `metric_name=arrow_count`, `unit=arrows`
  - `metric_name=distance`, `unit=m`
  - `metric_name=draw_length`, `unit=in`
  - **Baris opsional per anak panah (Flutter `v1.0.1+2`):** bila `arrowScores` terisi, tambahkan `metric_name=arrow_1..arrow_n`, `metric_value=0..10`, `unit=pts`. Saat *import*, pola `^(?:arrow_|a)(\d+)$` (`1..36`, bulat `0..10`) direkonstruksi menjadi `arrowScores` sekaligus menurunkan `arrowCount` & `totalScore`. Data lama tanpa baris `arrow_*` (seperti `sample-archery-log.csv`) tetap kompatibel penuh (`arrowScores: []`).
  - *Import* juga menerima CSV 1-baris-per-`entry_id` secara *graceful* dengan nilai default untuk metrik yang tidak tersedia.
- `status`: Default MVP saat ini adalah `logged`.
- `sanitized_flag`: Boolean string (`true` / `false`). Setelah melewati `sanitizeTrackerCsv()`, kolom ini selalu dipaksa menjadi `true`.
- `notes`: Di-escape sesuai RFC 4180 (dalam tanda kutip ganda `"..."` bila mengandung koma, kutip ganda, atau baris baru) dan dinetralkan dari *CSV formula injection* (`=`, `+`, `@`, atau `-` non-numerik diawali `'`).

*Catatan rencana masa depan:* Jika nantinya modul `routine`, `nutrition`, dan `remote_ops` atau enum status `done | partial | skipped` ditambahkan, perbarui kontrak ini beserta parser/serializer Web & Flutter secara serempak.

## 5. Kontrak Keamanan & Sanitasi (Non-Negotiable)
1. **Zero Secrets:** Dilarang keras menanam `GEMINI_API_KEY`, token, *password*, *connection string*, atau kredensial apa pun di kode *frontend*, APK Flutter, repositori Git, `.agents/environment.json`, maupun skrip *setup*. File `.env` wajib berada di `.gitignore` (hanya `.env.example` kosong yang di-commit).
2. **Pemisahan Rahasia:**
   - Di *Remote Agents*, gunakan *Network secrets* / plugin resmi dengan host terbatas.
   - Di backend produksi/lokal, `server/tracker-insight-route.mjs` hanya membaca `process.env.GEMINI_API_KEY` (dan opsional `process.env.GEMINI_MODEL`, default `gemini-2.5-flash`) lalu mengirim key melalui header **`x-goog-api-key`** (bukan query string URL).
   - Di Flutter APK, `AiInsightClient` hanya menerima URL backend `https://` untuk host remote (`http://` hanya diizinkan untuk `127.0.0.1`, `localhost`, dan `10.0.2.2`).
3. **Sanitasi Sebelum Simpan/Ekspor/`POST` (Idempoten, Web & Dart):**
   - `sanitizeText()` dan `sanitizeTrackerCsv()` di `public/js/csv-sanitizer.js` maupun `flutter_app/lib/services/csv_sanitizer.dart` wajib idempoten (pemrosesan ulang menghasilkan `redactedCount === 0` dan tidak menambah karakter sisa seperti `]]`).
   - Placeholder penyamaran standar MVP:
     - Blok *private key* PEM → `[REDACTED_PRIVATE_KEY]`
     - Kredensial tertanam di URL (`scheme://user:pass@host`) → `[REDACTED_CREDENTIAL]`
     - Header `Bearer` / `Basic` & token terkenal (`AIza...`, `sk-...`, `ghp_...`, `github_pat_...`, `xox...`, JWT, `tok_...`, `pat_...`) → `[REDACTED_TOKEN]`
     - Key-value `api_key`/`apikey`/`gemini_api_key`/`x-api-key`/`private_key` → `[REDACTED_API_KEY]`
     - Key-value `password`/`passwd`/`passphrase`/`pwd` → `[REDACTED_PASSWORD]`
     - Key-value `token`/`access_token`/`refresh_token`/`auth_token`/`id_token` → `[REDACTED_TOKEN]`
     - Key-value `secret`/`client_secret`/`api_secret`/`signing_secret` → `[REDACTED_SECRET]`
     - IPv4/IPv6 dengan port valid → `[REDACTED_IP_PORT]` (tanpa port → `[REDACTED_IP]`)
     - `hostname:port` (termasuk `localhost:3000`, tanpa memotong format jam seperti `14:30`) → `[REDACTED_HOST_PORT]`
     - Alamat email PII (Flutter `v1.2.0+5`, setelah kredensial URL agar `user:pass@host` tetap `[REDACTED_CREDENTIAL]`) → `[REDACTED_EMAIL]`
   - Sanitasi ulang (*zero-trust*) wajib dilakukan baik di klien sebelum mengirim maupun di server sebelum meneruskan ke Gemini API.
4. **Kontrak Backend `POST /api/tracker-insight` (`server/tracker-insight-route.mjs` & `server/index.mjs`):**
   - Metode selain `POST` → `405` (`Allow: POST`).
   - *Rate limiting* per IP (in-memory fixed window): default `RATE_LIMIT_MAX=15` dan `RATE_LIMIT_WINDOW_MS=60000` (`0` = nonaktif). Saat `TRUST_PROXY=true`, IP dibaca dari `Fly-Client-IP` lalu `X-Forwarded-For`; bila `false`, menggunakan `req.socket.remoteAddress`. Melampaui batas → `429` dengan header `Retry-After`, `X-RateLimit-Limit`, dan `X-RateLimit-Remaining`.
   - `Content-Type` harus mengandung `application/json` → `415` jika tidak.
   - Batas ukuran *body* maksimal **256 KB** (`256 * 1024` bytes), dicek dari header `Content-Length` maupun total byte stream → `413`.
   - Field wajib request JSON: `{ csv: string (non-empty), focus?: string (maks 200 char), dateFilter?: string, clientMeta?: object }`.
   - **Mode Mock Opt-in (`AI_INSIGHT_MOCK=true`):** Jika diaktifkan (default `false`), mode ini **selalu mengesampingkan `GEMINI_API_KEY`** hingga dihapus/`false`, tetap menjalankan validasi, rate limit, batas 256 KB, serta sanitasi server, lalu mengembalikan `200 OK` dengan `model: "mock-local-v1"` dan ringkasan berawalan `[MODE MOCK — AI_INSIGHT_MOCK=true]`.
   - **Mode Container (`API_ONLY=true` di `Dockerfile`):** Hanya mengekspos `GET`/`HEAD /api/health` (`{ ok, mode, mockEnabled, aiConfigured }`) dan `POST /api/tracker-insight`; rute Web UI (`/` dan `/sample-archery-log.csv`) mengembalikan `404` JSON. APK Flutter sudah membundle `assets/sample-archery-log.csv` secara lokal sehingga tidak terdampak.
   - Respons `200 OK`: `{ insight: string, model: string, redactedCount: number, generatedAt: string }`.
   - Respons gagal (`4xx`/`5xx`): `{ error: string }` dengan pemetaan: `400` (validasi/JSON rusak), `413` (>256 KB), `429` (rate limit lokal atau upstream dengan header `Retry-After`), `502` (error upstream/respons kosong/jaringan), `503` (`GEMINI_API_KEY` belum diset dan mock tidak aktif), `504` (timeout upstream).
   - Klien Web (`public/js/ai-client.js`) & Flutter (`flutter_app/lib/services/ai_insight_client.dart`) wajib menerapkan *timeout* (default `15s`, `AbortController` di Web / `HttpClient` timeout & cancel di Flutter), pencegahan *double-submit* (`IN_FLIGHT`), batas ukuran payload 256 KB di klien, serta penanganan `429`, `5xx`, *timeout*, *cancelled*, dan *network error*.
5. **Alur Kerja Agen (*Spec-Driven Development*):**
   - Sebelum perubahan besar/fitur baru, buat *Implementation Plan* dan *Task List* (`/plan`) dan tunggu persetujuan bila menyangkut perubahan kontrak.
   - **Ruang lingkup ketat:** Pastikan perubahan dilakukan di branch yang sesuai (`feat/archery-tracker-mvp` untuk Web/Backend, `feat/flutter-archery-tracker` untuk Flutter, `main` untuk `AGENTS.md`/dokumen/rencana/konfigurasi bersama). Hindari menambah *dependency* eksternal baru tanpa alasan teknis jelas.
   - **Verifikasi wajib sebelum selesai:**
     - Perubahan Web / Sanitasi / Backend: jalankan `npm test` di branch `feat/archery-tracker-mvp`.
     - Perubahan Flutter: jalankan `flutter analyze` dan `flutter test` di `flutter_app/` pada branch `feat/flutter-archery-tracker` (serta pastikan tidak ada *overflow* pada viewport `412×915` dan `1280×800`).
   - **Output ringkas:** Pada akhir tugas, laporkan daftar file yang berubah, ringkasan hasil uji, dan langkah verifikasi lokal singkat.
