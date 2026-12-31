# Implementation Plan — Material Design 3 & Option C Hybrid Navigation (`v1.1.0+3`)

## Goal Description

Refactor the Flutter native Android app ([flutter_app](flutter_app) on branch `feat/flutter-archery-tracker`) from a single 1,900-line vertically scrolling page into a **full Material Design 3** application using the **Option C hybrid navigation architecture** (Option B's 3-tab primary navigation + a module-ready `NavigationDrawer`), a dedicated **`Pengaturan & Data`** screen, persistent **Dark / Light / System** theming, and a minor version bump to **`1.1.0+3`** (`v1.1.0-apk`).

- **Mobile-first (Samsung Galaxy S26+ `< 900px`):** Bottom M3 `NavigationBar` in the thumb zone (**`Catat`** · **`Riwayat`** · **`AI Insight`**) + top-left `AppBar` trigger for a clean M3 `NavigationDrawer`.
- **Wide / Desktop (Samsung DeX `≥ 900px`):** Left M3 `NavigationRail` with smart 2-column layouts per tab (`Catat`: form + today's live KPI/recent sessions; `Riwayat`: history + `Grafik Tren Latihan` side by side; `AI Insight`: controls + preview/result side by side) and keyboard shortcuts (`Ctrl+1..3`, `Ctrl+,`, `Ctrl+Enter`).
- **State Preservation:** `IndexedStack` keeps partially entered `A1..An` scores and in-flight AI Insight requests intact across tab switches.
- **Zero New Dependencies:** All Material 3 components (`NavigationBar`, `NavigationRail`, `NavigationDrawer`, `SegmentedButton`, `FilterChip`, `ThemeExtension`) are already provided by `material_ui: ^1.1.0`.

```mermaid
flowchart TD
    App["KemanTrackerApp (ThemeMode: Dark / Light / System)"] --> Home["TrackerHomePage (Scaffold + AppBar + IndexedStack)"]
    Home --> Drawer["KemanNavigationDrawer (Modul: Panahan, Pengaturan & Data, Theme)"]
    Home --> MobileNav["NavigationBar (< 900px)"]
    Home --> DexNav["NavigationRail (>= 900px)"]

    Home --> Tab1["Tab 0: CatatTab (Form A1..An + Today KPI)"]
    Home --> Tab2["Tab 1: RiwayatTab (KPI + Riwayat + ScoreTrendCard)"]
    Home --> Tab3["Tab 2: AiInsightTab (Banner + Filter + AI Insight)"]

    Drawer -->|"Navigator.push"| Settings["SettingsDataPage (Pengaturan & Data)"]
    DexNav -->|"Rail Footer / Ctrl+,"| Settings
    Tab3 -->|"Atur URL CTA"| Settings

    Settings --> ThemeSeg["Tampilan: Gelap / Terang / Sistem"]
    Settings --> BackendCfg["URL Backend AI (HTTPS)"]
    Settings --> DataTools["Banner + Independent Export Filter + Backup/CSV + Reset Harian"]
```

---

## User Review Required

> [!IMPORTANT]
> **Settled Design Decisions (`/grill-me` Summary):**
> 1. **Drawer Scope:** Build M3 `NavigationDrawer` now with active **`Panahan`** module, tab shortcuts, **`Pengaturan & Data`**, quick theme selector, and version pill (`v1.1.0`) — **no `"Segera"` placeholders yet**, structured cleanly via an `AppModule` enum so future `AGENTS.md` modules (`Rutinitas`, `Nutrisi`, `Remote Ops`) plug in later.
> 2. **Dedicated `Pengaturan & Data` Screen:** Pushed as a standard M3 route (`Navigator.push` with Back button) from the Drawer, DeX rail footer, or the `"Atur URL"` link in `AI Insight`. Houses **Theme toggle**, **URL Backend AI**, **Backup JSON**, **Export CSV**, **Import CSV**, **Muat Contoh CSV**, **Reset Harian**, and **Tentang Aplikasi**. The 3rd primary tab is purely **`AI Insight`**.
> 3. **Independent Date Filters & Mandatory Banner:**
>    - **`Pengaturan & Data`** uses its own Export scope `FilterChip` row (default **`Semua`**) and its own `Reset Harian` target date picker (default **Hari Ini WIB**), with the mandatory banner `"Pastikan catatan log sudah disanitasi sebelum diekspor."` pinned at the top of the Data card.
>    - **`AI Insight`** uses its own compact date-range `FilterChip` row (`Hari Ini`, `7 Hari`, `Semua`, `Pilih Tanggal`), keeps the mandatory sanitization banner pinned at the top, and displays a quick `"Atur URL"` button to jump straight to `Pengaturan & Data`.
>    - **`Riwayat`** keeps its date filter and places **`Grafik Tren Latihan`** directly below **`Riwayat Latihan`** on mobile (`< 900px`) and side by side on Samsung DeX (`≥ 900px`).
> 4. **Full Material Design 3 + 3-Way Theme:** Persistent `ThemeMode` (`Gelap` default / `Terang` / `Ikuti Sistem`). Dark keeps Warm Obsidian & Ottoman Brass (`#11110F` / `#D4A259`); Light uses Warm Parchment & Deep Bronze (`#F7F3EB` / `#FFFFFF` / `#966820`) with WCAG AA contrast across every widget including `ScoreTrendCard`, `ArrowScoresInput`, and `KemanBowMark`.
> 5. **Post-Save Flow:** Tapping **`Simpan Sesi`** stays on **`Catat`** (ready for the next end of arrows), updates the today summary, and shows a floating M3 `SnackBar` with a **`Lihat Riwayat`** action button.
> 6. **Version & Branch Scope:** Bump `flutter_app/pubspec.yaml` to **`1.1.0+3`** (`versionCode=3` upgrades `1.0.1+2` in-place on Galaxy S26+ preserving saved sessions) → triggers CI release **`v1.1.0-apk`** on `feat/flutter-archery-tracker` only (`feat/archery-tracker-mvp` untouched) + docs sync PR to `main`.

---

## Proposed Changes

### 1. Versioning, Navigation Models & Theme Persistence

#### [MODIFY] [pubspec.yaml](flutter_app/pubspec.yaml)
- Bump `version: 1.0.1+2` → `version: 1.1.0+3` so Android performs an in-place upgrade and `.github/workflows/build-apk.yml` publishes `v1.1.0-apk`.

#### [MODIFY] [storage_service.dart](flutter_app/lib/services/storage_service.dart)
- Add `storageKeyThemeMode = 'keman_theme_mode_v1'`.
- Add `Future<ThemeMode> loadThemeMode()` (returns `ThemeMode.dark` when unset or invalid) and `Future<void> saveThemeMode(ThemeMode mode)` storing `'dark'`, `'light'`, or `'system'`.

#### [NEW] [app_navigation.dart](flutter_app/lib/models/app_navigation.dart)
- Define `AppModule` enum (initially `archery` — `'Panahan'`, `Icons.gps_fixed`, cleanly extensible for `routine`, `nutrition`, `remoteOps` later).
- Define `TrackerTab` enum (`catat`, `riwayat`, `aiInsight`) with label, icon, and selectedIcon metadata.
- Move `DateFilterMode` (`today`, `sevenDays`, `all`, `specificDate`) here and add a single shared pure function `List<ArcherySession> filterSessionsByDate(List<ArcherySession> entries, {required DateFilterMode mode, String specificDateWib = ''})` (sorted newest-first by `dateWib` then `createdAt`) used consistently by `RiwayatTab`, `AiInsightTab`, and `SettingsDataPage`.
- Define `const String appVersionLabel = '1.1.0+3';` and `const String appPackageId = 'id.adhikka.keman.tracker';` for display in the Drawer and `Pengaturan & Data`.

---

### 2. Full Material Design 3 Theme System (`Dark` + `Light`)

#### [MODIFY] [keman_theme.dart](flutter_app/lib/theme/keman_theme.dart)
- Introduce `KemanPalette extends ThemeExtension<KemanPalette>` carrying semantic tokens (`canvas`, `surface`, `elevated`, `input`, `bannerBg`, `bannerText`, `borderSubtle`, `borderStrong`, `borderAccent`, `textPrimary`, `textSecondary`, `textMuted`, `accent`, `accentHover`, `accentInk`, `accentSoft`, `accentTextLight`, `danger`, `dangerBg`, `dangerSolid`, `dangerText`, `success`, `successBg`, `successText`, `warningBg`, `warningText`, `chartGlowTop`, `chartGlowBottom`, `notesText`) with `copyWith`, `lerp`, and `static KemanPalette of(BuildContext context)` (falling back gracefully to `KemanPalette.dark` or `KemanPalette.light` by `Theme.of(context).brightness`).
- Define two curated palettes:
  - **`KemanPalette.dark`:** Existing Warm Obsidian & Ottoman Brass (`#11110F` canvas, `#191815` surface, `#22211C` elevated, `#141310` input, `#ECE8DF` text, `#D4A259` accent).
  - **`KemanPalette.light`:** Warm Parchment & Deep Bronze (`#F7F3EB` canvas, `#FFFFFF` surface, `#EFEAE0` elevated, `#F3EFE6` input, `#1F1C17` primary text, `#5A5347` secondary text, `#787062` muted text, `#966820` deep bronze accent, `#FFFFFF` on-accent, `#6B4710` accent text, `#B33A2E` danger, `#246D47` success).
- Provide `buildKemanDarkTheme()`, `buildKemanLightTheme()`, and keep `buildKemanTheme()` returning `buildKemanDarkTheme()` for backward compatibility with existing tests.
- Configure full Material 3 component themes in `ThemeData`:
  - `AppBarTheme` (surface color, zero scrolled tint distortion, clean bottom hairline border)
  - `NavigationBarThemeData` (brass/bronze active pill indicator `accentSoft`, clear selected vs. unselected icons/labels)
  - `NavigationRailThemeData` (matching pill indicator, elevation 0, hairline border)
  - `NavigationDrawerThemeData` (matching pill indicator, clean surface)
  - `CardThemeData` (rounded `16px`, subtle `borderSubtle` outline, `surfaceTintColor: Colors.transparent`)
  - `ChipThemeData` (M3 `FilterChip` styling for date ranges & presets)
  - `SegmentedButtonThemeData` (3-way theme selector styling)
  - `InputDecorationTheme`, `SnackBarThemeData`, `DialogThemeData`, `DividerThemeData`.

#### [MODIFY] [main.dart](flutter_app/lib/main.dart)
- Convert `KemanTrackerApp` to a `StatefulWidget` with optional `StorageService? storageService` and `ThemeMode? initialThemeMode` (for deterministic testing).
- Load persisted `ThemeMode` from `StorageService.loadThemeMode()` on startup (default `ThemeMode.dark`).
- Provide `theme: buildKemanLightTheme()`, `darkTheme: buildKemanDarkTheme()`, `themeMode: _themeMode`.
- Update `SystemChrome.setSystemUIOverlayStyle` via `AnnotatedRegion<SystemUiOverlayStyle>` according to effective brightness (`dark` vs `light`) so Android status bar and system navigation bar icons always stay legible on Galaxy S26+.

---

### 3. Theme-Aware Widgets & Reusable M3 Building Blocks

#### [MODIFY] [bow_mark.dart](flutter_app/lib/widgets/bow_mark.dart)
- Read `KemanPalette.of(context)` and pass background, border, string, bow arc, and arrow colors into `_BowMarkPainter` (updating `shouldRepaint` to compare colors) so the Turkish bow emblem looks sharp in both Dark and Light mode.

#### [MODIFY] [arrow_scores_input.dart](flutter_app/lib/widgets/arrow_scores_input.dart)
- Replace all hardcoded `KemanColors.*` and `Color(0x...)` literals with `KemanPalette.of(context)` so cells, active highlight, quick-tap buttons, and the `Terisi k/n` badge render cleanly in both Dark and Light themes.

#### [MODIFY] [score_trend_card.dart](flutter_app/lib/widgets/score_trend_card.dart)
- Replace all hardcoded `KemanColors.*` and `Color(0x...)` literals inside `ScoreTrendCard` and `_ScoreTrendPainter` with `KemanPalette.of(context)` (passing `palette` into `_ScoreTrendPainter` and comparing `oldDelegate.palette != palette` in `shouldRepaint`).
- Wrap the card with M3 `Card` styling while keeping the exact `"Grafik Tren Latihan"` label, `"Pilih Tanggal"` button, tap-to-inspect readout, and 7-day UTC-safe `Total Skor` chart logic unchanged.

#### [NEW] [keman_common_widgets.dart](flutter_app/lib/widgets/keman_common_widgets.dart)
Extract clean, theme-aware Material 3 shared widgets:
- `SanitizationBanner`: Renders the mandatory `"Pastikan catatan log sudah disanitasi sebelum diekspor."` banner with shield icon.
- `KemanSectionCard`: Consistent M3 `Card` container (`16px` radius, `16px` padding, subtle outline border).
- `DateFilterChipBar`: Native M3 `FilterChip` bar (`Hari Ini`, `7 Hari`, `Semua`, `Pilih Tanggal`) reused independently by `RiwayatTab`, `AiInsightTab`, and `SettingsDataPage`.
- `SessionSummaryStrip`: 2×2 (mobile) or 4-column (DeX) KPI strip (`SESI`, `TOTAL PANAH`, `TOTAL SKOR`, `RATA-RATA / PANAH`).
- `SessionHistoryCard`: Session card with metadata, `pts` + `/ panah`, collapsible `A1:x` badges (`> 12` toggle), notes, entry ID, and `Hapus` button.

---

### 4. Navigation Shell, Modular Tabs & `Pengaturan & Data` Screen

#### [NEW] [keman_navigation_drawer.dart](flutter_app/lib/widgets/keman_navigation_drawer.dart)
- Material 3 `NavigationDrawer` containing:
  - Header: `KemanBowMark`, `"Keman Tracker"`, subtitle `"Panahan Tradisional"`, and version pill (`v1.1.0`).
  - **MODUL** section: active `Panahan` destination (`NavigationDrawerDestination`) driven by `AppModule.values` (no `'Segera'` placeholders; ready to append future modules cleanly).
  - **MENU** section: direct links to `Catat`, `Riwayat`, `AI Insight`, and **`Pengaturan & Data`** (opens `SettingsDataPage`).
  - Footer: Compact **Tema** quick-toggle row (`Gelap` / `Terang` / `Sistem` icon buttons or compact `SegmentedButton<ThemeMode>`) so the user can also switch theme straight from the Drawer.

#### [NEW] [catat_tab.dart](flutter_app/lib/screens/tabs/catat_tab.dart)
- **Mobile (`< 900px`):** Compact `"Hari Ini"` live summary pill (`X sesi · Y panah · Z pts`, tappable to jump to `Riwayat`) above the **`Input Sesi Cepat`** M3 card (Busur, Draw Length + presets, Teknik + Tanggal, Jarak + Jumlah Anak Panah stepper/presets, `ArrowScoresInput` `A1..An`, read-only `Total Skor` & `Rata-rata`, Catatan Rilis + live sanitization warning, `Simpan Sesi` / `Reset Form`).
- **DeX (`≥ 900px`):** 2-column split — Left (`400px`) `Input Sesi Cepat` with `Ctrl+Enter` hint; Right (`Expanded`) Today's live `SessionSummaryStrip` + `"Sesi Terbaru Hari Ini"` preview card (up to 3 latest sessions + `"Lihat Semua di Riwayat"` button).

#### [NEW] [riwayat_tab.dart](flutter_app/lib/screens/tabs/riwayat_tab.dart)
- **Mobile (`< 900px`):** `SessionSummaryStrip` (`wide: false`) → **`Riwayat Latihan`** (`DateFilterChipBar` + session list / empty state with quick `"Muat Contoh CSV"` shortcut if empty) → **`Grafik Tren Latihan`** (`ScoreTrendCard`) directly below.
- **DeX (`≥ 900px`):** `SessionSummaryStrip` (`wide: true`) across top → 2-column `Row` below: Left (`Expanded(flex: 6)`) **`Riwayat Latihan`**, Right (`Expanded(flex: 5)`) **`Grafik Tren Latihan`** side by side.

#### [NEW] [ai_insight_tab.dart](flutter_app/lib/screens/tabs/ai_insight_tab.dart)
- Mandatory `SanitizationBanner` pinned at the top.
- Independent `DateFilterChipBar` (`Hari Ini`, `7 Hari`, `Semua`, `Pilih Tanggal`, defaulting to `Semua`) + session count & payload badge (`... / 256 KB`).
- Backend URL status row: shows configured backend host (sanitized display) or `"URL Backend AI belum diatur"` with a one-tap **`Atur URL`** button opening `SettingsDataPage`.
- `Fokus Evaluasi (opsional)` input, **`Analisis dengan AI`** / **`Batal`** (when loading), **`Pratinjau CSV Tersanitasi`** toggle, status alert box, and AI result card.
- **DeX (`≥ 900px`):** 2-column split — Left controls + action buttons, Right CSV preview / AI result panel.

#### [NEW] [settings_data_page.dart](flutter_app/lib/screens/settings_data_page.dart)
Pushed Material 3 route (`Scaffold` + `AppBar(title: Text('Pengaturan & Data'))`):
1. **Tampilan (Tema):** M3 `SegmentedButton<ThemeMode>` with `Gelap`, `Terang`, and `Sistem` segments (immediately updates app theme and persists via `StorageService`).
2. **Backend AI:** `URL Backend AI (opsional, HTTPS)` text field + **`Simpan URL`** button (`FilledButton.tonal`) with saved confirmation feedback.
3. **Data & Sanitasi:**
   - Mandatory `SanitizationBanner` pinned at the top of the card.
   - **Cakupan Export CSV:** Independent `DateFilterChipBar` defaulting to **`Semua`** with live count (`N sesi siap diekspor`).
   - Action buttons: **`Backup JSON`** (all entries), **`Export CSV`** (scoped to export filter), **`Import CSV`**, **`Muat Contoh CSV`**.
   - Divider + **Reset Harian:** Explicit date selector row defaulting to today WIB (`Tanggal target: YYYY-MM-DD · N sesi`) + danger **`Reset Harian`** button opening the M3 `AlertDialog` confirmation (`Konfirmasi Reset Harian`).
4. **Tentang Aplikasi:** `Keman Tracker`, `Versi 1.1.0+3`, `Package ID: id.adhikka.keman.tracker`, `Penyimpanan: Offline-first (perangkat lokal)`.

#### [MODIFY] [tracker_home_page.dart](flutter_app/lib/screens/tracker_home_page.dart)
- Slim coordinator managing shared state (`_entries`, `_activeTab`, form controllers & `_arrowScores`, independent filter states for `Riwayat` & `AI Insight`, `_trendDateWib`, `_backendUrl`, AI client).
- Material 3 `AppBar`:
  - Mobile (`< 900px`): leading menu button opening `KemanNavigationDrawer`, compact `KemanBowMark`, title (`Keman Tracker` / active tab subtitle), trailing WIB date chip.
  - DeX (`≥ 900px`): `NavigationRail` on the left (leading menu button to open Drawer + bow mark, 3 destinations `Catat` / `Riwayat` / `AI Insight`, trailing `Pengaturan & Data` icon button + quick theme cycle button pinned at bottom).
- Body: `IndexedStack(index: _activeTab.index, children: [CatatTab(...), RiwayatTab(...), AiInsightTab(...)])`.
- Keyboard shortcuts via `CallbackShortcuts`: `Ctrl/Cmd+Enter` (save session when on `Catat`), `Ctrl+1/2/3` (switch tabs), `Ctrl+,` (open `SettingsDataPage`).
- Post-save feedback: Stay on `Catat`, clear `A1..An` & notes, show M3 `SnackBar` with `"Lihat Riwayat"` action button switching to `TrackerTab.riwayat`.

---

### 5. Documentation, Tests & Release Sync

#### [MODIFY] [README.md](README.md) *(on `feat/flutter-archery-tracker`)*
- Update release tag reference to `v1.1.0-apk` and document the Material Design 3 adaptive navigation (`NavigationBar` / `NavigationRail` / `NavigationDrawer`), `Pengaturan & Data`, and Dark/Light/System themes.

#### [MODIFY] [widget_test.dart](flutter_app/test/widget_test.dart)
- Update mobile (`412×915`) and DeX (`1280×800`) end-to-end tests for the 3-tab navigation flow:
  - Save sanitized session on `Catat`, tap `"Lihat Riwayat"` (or `Riwayat` tab), verify redacted text, `A1:8..A6:8` badges, and `Grafik Tren Latihan` below `Riwayat Latihan` on mobile & side by side on DeX (`dx` right of `Riwayat Latihan`).
  - Switch to `AI Insight`, verify mandatory banner, independent filter chips, and `"Atur URL"` navigation to `Pengaturan & Data`.
  - Open Drawer → `Pengaturan & Data`, verify mandatory banner, `Reset Harian` confirmation dialog, and Backend URL save.

#### [MODIFY] [arrow_scores_input_test.dart](flutter_app/test/arrow_scores_input_test.dart)
- Update the `>12` badges test to navigate to the `Riwayat` tab after tapping `Simpan Sesi` before verifying `+6 lainnya` / `Ringkas`.

#### [NEW] [navigation_theme_test.dart](flutter_app/test/navigation_theme_test.dart)
- Verify `IndexedStack` preserves half-entered `A1..An` scores across `Catat` → `Riwayat` → `AI Insight` → `Catat`.
- Verify `NavigationBar` renders on `< 900px` and `NavigationRail` renders on `≥ 900px` without overflow.
- Verify `NavigationDrawer` shows active `Panahan` module (no `'Segera'` placeholders) and opens `Pengaturan & Data`.
- Verify 3-way theme switching (`Gelap` → `Terang` → `Sistem`), persistence in `SharedPreferences` (`keman_theme_mode_v1`), and clean rendering in Light mode on both `412×915` and `1280×800`.
- Verify independent export scope filter & reset date picker in `Pengaturan & Data`.

#### Branch & CI Release Scope
1. Commit & push changes strictly to **`feat/flutter-archery-tracker`** (`feat/archery-tracker-mvp` untouched).
2. Watch GitHub Actions `Build Android APK (Keman Tracker)` until **`v1.1.0-apk`** release assets (`keman-tracker-v1.1.0-arm64-release.apk` & `keman-tracker-v1.1.0-debug.apk`) are published and verified.
3. Open a docs sync Pull Request into **`main`** updating `AGENTS.md`, `README.md`, and archiving `docs/plans/m3_hybrid_navigation_plan.md`.

---

## Verification Plan

### Automated Tests
Run inside `flutter_app`:
```bash
/opt/flutter/bin/flutter analyze --no-pub
/opt/flutter/bin/flutter test --no-pub
```
Also verify strict branch isolation on `feat/flutter-archery-tracker`:
```bash
git ls-tree --name-only HEAD
```
*(Must contain strictly `.github`, `.gitignore`, `README.md`, `flutter_app`.)*

And verify GitHub Release assets after CI finishes:
```bash
gh release view v1.1.0-apk --repo adhikka/adhikka-keman-archery-tracker --json tagName,name,url,assets
```

### Manual Verification (Samsung Galaxy S26+ & Samsung DeX)
1. Install `keman-tracker-v1.1.0-arm64-release.apk` directly over `v1.0.1` on Galaxy S26+ and confirm existing sessions remain intact.
2. On **Catat**, enter `A1..A3` partially, switch to **Riwayat** and **AI Insight**, then return to **Catat** — verify `A1..A3` values are preserved.
3. Complete `A1..An`, tap **Simpan Sesi**, verify the **`Lihat Riwayat`** SnackBar jumps directly to **Riwayat** where `Grafik Tren Latihan` sits below `Riwayat Latihan`.
4. Open the **Navigation Drawer** (top-left menu or left-edge swipe), open **Pengaturan & Data**, toggle **Gelap / Terang / Sistem**, restart the app, and confirm the selected theme persists with sharp contrast across inputs, cards, and line chart.
5. Verify **Export CSV** scope selector, **Backup JSON**, **URL Backend AI**, and **Reset Harian** confirmation dialog inside **Pengaturan & Data**.
6. Launch in **Samsung DeX** (window width `≥ 900px`) and verify the left `NavigationRail`, 2-column tab views, and `Ctrl+1/2/3`, `Ctrl+,`, `Ctrl+Enter` shortcuts.
