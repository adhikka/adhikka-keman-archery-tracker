# Implementation Plan — `Riwayat` Daily Vertical Timeline Grouping (`v1.1.1+4`)

## Goal Description

Upgrade [`RiwayatTab`](flutter_app/lib/screens/tabs/riwayat_tab.dart) in the Flutter native Android app ([flutter_app](flutter_app) on branch `feat/flutter-archery-tracker`) from a flat list of session cards into **Option 3 — Vertical Date Timeline + Collapsible Daily Summary Header**, complete with **per-day collapse/expand**, **persistent hide/unhide dates**, an optional **left date-rail visibility toggle**, and prominent **per-session average arrow points (`Rata-rata: X,XX / panah`)** on every child session detail card, released as **`v1.1.1+4`** (`v1.1.1-apk`).

- **Zero new external dependencies:** Localized Indonesian weekday/month formatting, daily grouping/aggregation, vertical brass timeline rail, and Material 3 bottom sheet are all built with pure Dart & `material_ui`.
- **Dark & Light theme parity:** Every new widget reads `KemanPalette.of(context)` so both Warm Obsidian & Brass (Dark) and Warm Parchment & Deep Bronze (Light) remain crisp.
- **Galaxy S26+ & Samsung DeX:** Preserves `SessionSummaryStrip` on top and `Grafik Tren Latihan` (`ScoreTrendCard`) directly below `Riwayat Latihan` on mobile (`< 900dp`) and side by side on Samsung DeX (`≥ 900dp`).

```mermaid
flowchart TD
    Home["TrackerHomePage (State: entries, hiddenDates, hideTimelineRail)"] --> Riwayat["RiwayatTab (KPI Strip + Timeline + ScoreTrendCard)"]
    Home --> Storage["StorageService (SharedPreferences: hidden_dates_v1 & hide_timeline_rail_v1)"]

    Riwayat --> Grouper["groupSessionsByDay() -> List of DailyHistoryGroup"]
    Riwayat --> UtilityBar["Utility Bar (Hidden Pill / Tampilan + Lipat Semua)"]
    UtilityBar -->|"Open M3 Sheet"| ManageSheet["ManageHiddenDatesSheet (Kelola Tampilan Tanggal)"]

    Grouper --> DayCard["DailyTimelineGroupCard (Left Rail + Collapsible Summary Header)"]
    DayCard -->|"Expanded"| DetailCard["TimelineSessionDetailCard (pts + Rata-rata/panah + Override Pills + A1..An)"]
    DayCard -->|"Tap Eye-Off"| HideFlow["Hide Date + Floating SnackBar (Urungkan / Undo)"]
```

---

## User Review Required

> [!IMPORTANT]
> **Settled Design Decisions (`/grill-me` + Approved Mockup Summary):**
> 1. **Daily Header Fields (Always visible, expanded or collapsed):** Date (`Kam, 31 Des 2026 · N sesi`), Bow (`bowSummary`), Draw Length (`DL`), Teknik, Jarak (comma-joined when mixed, e.g., `18 m, 25 m`), **Total (`Total: X pts`)**, and **Average per session (`Rata-rata: Y,Y / sesi`)** with subtle daily `/ panah` underneath.
> 2. **Per-Session Detail Card Metrics:** Every child session card displays **`Sesi #N · HH:mm · X panah`** (newest on top, numbered chronologically `#1` = earliest round), compact override pill(s) **only** for setup fields differing from the day's primary setup, right-aligned **`Total Skor (pts)`** stacked directly above **`Rata-rata: X,XX / panah`** (average of all arrow points in that session), `A1..An` badges (`> 12` collapsible), notes, `entry_id`, and **`Hapus`**.
> 3. **Default Expand / Collapse & Auto-Unhide:** Only the **newest visible date** starts expanded (older dates start collapsed); utility bar provides **`Lipat Semua` / `Buka Semua`**. Saving a new session for a hidden date or explicitly selecting that date via **`Pilih Tanggal`** automatically **unhides** it.
> 4. **Hide Date UX & Scope:** Tapping the eye-off icon hides the date immediately (no confirmation dialog) and shows a floating M3 `SnackBar` with **`Urungkan`** (Undo). Hiding is **display-only on `Riwayat Latihan`** (KPI strip, `Grafik Tren Latihan`, Backup JSON, and Export CSV remain untouched). If all dates in the active filter are hidden, an empty state displays **`Tampilkan Semua Tanggal`**.
> 5. **Persistence & Compact Rail Toggle:** Hidden dates (`keman_hidden_dates_v1`) and left date-rail visibility (`keman_hide_timeline_rail_v1`, default `false`) persist across restarts in `SharedPreferences`. **`Kelola Tampilan Tanggal`** bottom sheet is always reachable via the **`N disembunyikan · Kelola`** pill (when hidden dates exist) or the compact **`Tampilan`** button in the utility bar.
> 6. **Version & Release:** Bump to **`1.1.1+4`** (Flutter branch `feat/flutter-archery-tracker` only → CI release **`v1.1.1-apk`**; `feat/archery-tracker-mvp` untouched) + `main` docs sync PR updating `AGENTS.md`, `README.md`, `docs/use-cases.md` (`UC-02`), and archiving this plan.

---

## Proposed Changes

### 1. Version Sync & Persistence Keys

#### [MODIFY] [pubspec.yaml](flutter_app/pubspec.yaml)
- Bump `version: 1.1.0+3` → `version: 1.1.1+4` (`versionCode=4` upgrades `1.1.0+3` in-place on Galaxy S26+).

#### [MODIFY] [app_navigation.dart](flutter_app/lib/models/app_navigation.dart)
- Sync `appVersionName = '1.1.1'` and `appVersionLabel = '1.1.1+4'` (per `/flutter-apk-release` runbook).

#### [MODIFY] [storage_service.dart](flutter_app/lib/services/storage_service.dart)
- Add constants:
  - `const String storageKeyHiddenDates = 'keman_hidden_dates_v1';`
  - `const String storageKeyHideTimelineRail = 'keman_hide_timeline_rail_v1';`
- Add persistence methods (returning safe defaults on error):
  - `Future<Set<String>> loadHiddenDates()` / `Future<void> saveHiddenDates(Set<String> dates)` (stored via `getStringList` / `setStringList`, sorted ISO dates).
  - `Future<bool> loadHideTimelineRail()` / `Future<void> saveHideTimelineRail(bool hide)` (default `false`).

---

### 2. Pure Dart Daily Grouping Model & Indonesian Date Formatters

#### [NEW] [daily_history_group.dart](flutter_app/lib/models/daily_history_group.dart)
- Pure UTC-safe Indonesian date helpers (no external `intl` package):
  - `formatIndonesianDateWib(String dateWib)` → e.g. `'Kam, 31 Des 2026'` (fallback to raw `dateWib` if non-ISO).
  - `extractTimelineRailParts(String dateWib)` → `({String day, String month})` e.g. `(day: '31', month: 'Des')`.
  - `formatSessionClockWib(String createdAt)` → converts valid ISO timestamp containing `'T'` to UTC+7 `'HH:mm'` (returns `null` if missing/invalid).
- Immutable models:
  - `NumberedDailySession`: `session` (`ArcherySession`), `sequenceNumber` (`int`, `1` = earliest round of the day, `N` = latest), `wibClock` (`String?`), `overridePills` (`List<String>`).
  - `DailyHistoryGroup`: `dateWib`, `formattedDate`, `railDay`, `railMonth`, `sessions` (newest-first), `sessionCount`, `totalArrows`, `totalScore`, `averagePerSession`, `averagePerArrow`, `primaryBow`, `bowSummary`, `primaryDrawLength`, `drawLengthSummary`, `primaryTechnique`, `techniqueSummary`, `primaryDistanceLabel`, `distanceSummary`.
- Pure function `List<DailyHistoryGroup> groupSessionsByDay(List<ArcherySession> entries)`:
  - Groups sessions by `dateWib`, ordered newest-date-first.
  - Within each day, orders chronologically oldest→newest to assign `sequenceNumber` `1..N`, then reverses to newest-first (`Sesi #N` → `Sesi #1`).
  - Determines each setup field's primary value by highest frequency (tie-breaker: latest session in that day).
  - Summarizes header fields: unique distances joined (`18 m, 25 m`), unique DL (`DL 28", 29"`), unique techniques (`thumb-draw, Slavic`), and bow summary (`<primaryBow>` or `<primaryBow> (+K lainnya)` when `> 1` unique bows).
  - Computes compact `overridePills` per child session containing **only** fields that differ from the day's primary value (e.g. `['25 m']`, or `['DL 29"', 'Slavic']`).

---

### 3. Option 3 Vertical Date Timeline Widgets & Manage Hidden Sheet

#### [NEW] [daily_history_timeline.dart](flutter_app/lib/widgets/daily_history_timeline.dart)
Contains three cohesive, theme-aware (`KemanPalette.of(context)`) Material 3 widgets:
1. **`DailyTimelineGroupCard`:**
   - Uses a clean `Row` + `Stack` vertical brass connector line (`1.5px` wide, no `IntrinsicHeight` overhead) connecting the `44×44` circular date node (`31` / `Des`, bright accent when expanded, muted when collapsed) down past its indented child cards.
   - When `hideTimelineRail == true`, omits the left `44px` rail column cleanly so cards span 100% width.
   - **Daily Summary Header Card** (tappable to toggle expand/collapse):
     - Row 1: Date & count (`Kam, 31 Des 2026 · 3 sesi`) + top-right action buttons: **eye-off** `IconButton(key: Key('hide_date_${group.dateWib}'))` and **chevron** `IconButton(key: Key('toggle_date_${group.dateWib}'))`.
     - Row 2: Bow summary (`group.bowSummary`).
     - Row 3: Compact metadata (`${group.drawLengthSummary} · ${group.techniqueSummary} · ${group.distanceSummary}`).
     - Row 4:
       - When **expanded**: two emphasized stat tiles — **`Total: X pts`** and **`Rata-rata: Y,Y / sesi`** (with subtle `Z,ZZ / panah` below).
       - When **collapsed**: compact single-line summary (`Total: X pts · Rata-rata: Y,Y / sesi (Z,ZZ / panah)`).
   - **Expanded Children:** Indented slightly along the vertical brass connector, rendering a `TimelineSessionDetailCard` for each `NumberedDailySession`.
2. **`TimelineSessionDetailCard`:**
   - Elevated card (`palette.elevated`, `12px` radius, `palette.borderSubtle` border).
   - Top row:
     - Left: **`Sesi #N · HH:mm · X panah`** (omits `HH:mm` if `wibClock == null`) + any amber `overridePills` (e.g., `25 m`, different bow/DL/technique).
     - Right: stacked tabular monospace metrics:
       - **`X pts`** (`16px`, bold, `palette.accent`)
       - **`Rata-rata: Y,YY / panah`** (`11.5px`, `palette.accentTextLight`, `Key('session_avg_${entry.id}')` — average of all arrow points in that session).
   - `A1..An` score badges (`9–10` highlighted in `palette.accentSoft`, collapsible past 12 arrows with existing `Key('toggle_arrows_${entry.id}')` & `+N lainnya` / `Ringkas`).
   - Optional sanitized notes (`palette.notesText`).
   - Compact footer with `entry.id` and `Hapus` `TextButton`.
3. **`ManageHiddenDatesSheet`** (launched via `showModalBottomSheet`):
   - Drag handle + header **`Kelola Tampilan Tanggal`** + close icon.
   - M3 `SwitchListTile(key: const Key('toggle_timeline_rail_switch'))`: **`Sembunyikan kolom tanggal di kiri`** / *"Mode lebar tanpa lingkaran tanggal di sisi kiri"*.
   - Divider + **`TANGGAL DISEMBUNYIKAN (N)`** section:
     - Lists each hidden date (derived from `allEntries`, showing formatted date, bow summary, session count & total pts) with an amber-outlined **`Tampilkan`** button (`Key('unhide_date_${group.dateWib}')`) — plus clean empty note when `0` dates are hidden.
   - Subtle amber info banner: *"Menyembunyikan tanggal hanya menyaring tampilan Riwayat. Data tetap tersimpan aman dan tetap ikut Export CSV."*
   - Full-width **`Tampilkan Semua Tanggal`** button (`Key('unhide_all_dates_btn')`) when hidden dates exist.

---

### 4. Wire Into `RiwayatTab` & `TrackerHomePage`

#### [MODIFY] [riwayat_tab.dart](flutter_app/lib/screens/tabs/riwayat_tab.dart)
- Convert `RiwayatTab` to a `StatefulWidget` (or maintain expansion state locally while receiving persisted `hiddenDates` and `hideTimelineRail` from `TrackerHomePage`):
  - Track `_expandedDates` (`Set<String>`) and `_hasUserToggledExpansion` (`bool`): when visible groups change and the user hasn't explicitly collapsed all, auto-expand the **newest visible date** (`visibleGroups.first.dateWib`) while keeping older dates collapsed.
  - Keep `SessionSummaryStrip(entries: filteredEntries, wide: isDexWide)` using **all `filteredEntries`** (unaffected by `hiddenDates`).
  - Keep `ScoreTrendCard(entries: allEntries, ...)` untouched directly below `Riwayat Latihan` on mobile (`< 900dp`) and side by side on Samsung DeX (`≥ 900dp`).
  - Inside `Riwayat Latihan` card, directly below `DateFilterChipBar`, add the compact **Timeline Utility Bar**:
    - Left: when `hiddenInAllCount > 0`, show amber pill **`N tanggal disembunyikan · Kelola`** (`Key('hidden_dates_chip')`); otherwise show compact **`Tampilan`** button (`Key('manage_timeline_display_btn')`) — both open `ManageHiddenDatesSheet`.
    - Right (when `visibleGroups.isNotEmpty`): **`Lipat Semua`** / **`Buka Semua`** toggle (`Key('toggle_collapse_all_btn')`).
  - Render `DailyTimelineGroupCard` list for `visibleGroups`.
  - Handle the **all-filtered-dates-hidden** empty state cleanly with **`Semua tanggal pada filter ini disembunyikan`** + **`Tampilkan Semua Tanggal`** button (`Key('empty_unhide_all_btn')`).

#### [MODIFY] [tracker_home_page.dart](flutter_app/lib/screens/tracker_home_page.dart)
- Add `ValueNotifier<Set<String>> _hiddenDatesNotifier` and `ValueNotifier<bool> _hideTimelineRailNotifier`, loaded during `_bootstrap()` from `StorageService` and persisted on every change.
- Add handlers:
  - `_hideDate(String dateWib)`: adds `dateWib` to `_hiddenDatesNotifier`, persists, and shows floating `SnackBar("Tanggal $dateWib disembunyikan")` with `SnackBarAction(label: 'Urungkan', onPressed: () => _unhideDate(dateWib))`.
  - `_unhideDate(String dateWib)` and `_unhideAllDates()`: updates & persists `_hiddenDatesNotifier`.
  - `_setHideTimelineRail(bool hide)`: updates & persists `_hideTimelineRailNotifier`.
- **Auto-unhide rules:**
  - In `_saveSession()`: if `_hiddenDatesNotifier.value.contains(_formDateWib)`, automatically remove `_formDateWib` from hidden dates and persist.
  - In `RiwayatTab`'s `onPickFilterDate` callback (`Pilih Tanggal`): if `_hiddenDatesNotifier.value.contains(pickedDate)`, automatically unhide `pickedDate` and persist.
- Pass `hiddenDates`, `hideTimelineRail`, and callbacks into `RiwayatTab`.

---

### 5. Documentation, Tests & Release Workflow

#### [MODIFY] [README.md](README.md) *(on `feat/flutter-archery-tracker`)*
- Update release link to `v1.1.1-apk` and document daily timeline grouping, collapse/hide dates (`keman_hidden_dates_v1`, `keman_hide_timeline_rail_v1`), and per-session arrow average.

#### [NEW] [daily_history_timeline_test.dart](flutter_app/test/daily_history_timeline_test.dart)
- **Unit tests (`daily_history_group.dart`):**
  - Indonesian date & timeline rail formatting (`2026-12-31` → `Kam, 31 Des 2026`, `31` / `Des`).
  - Grouping multi-day sessions newest-date-first, chronological `#1..#N` numbering shown newest-first (`#3 -> #2 -> #1`), exact `totalScore`, `averagePerSession`, and `averagePerArrow`.
  - Mixed-setup detection: primary setup frequency + latest tie-break, header summary (`18 m, 25 m`, `Bow A (+1 lainnya)`), and child `overridePills` containing only differing fields.
- **Widget tests (Galaxy S26+ `412×915` Dark & Light + DeX `1280×800`):**
  - Default expand/collapse (newest date expanded, older date collapsed) + individual toggle + `Lipat Semua` / `Buka Semua`.
  - Per-session detail card displays both `pts` and `Rata-rata: X,XX / panah`.
  - Hide date via eye-off icon → date disappears from `Riwayat Latihan`, KPI strip stays unchanged, `Urungkan` restores it; re-hiding persists in `SharedPreferences` (`keman_hidden_dates_v1`).
  - Hiding all dates shows `Tampilkan Semua Tanggal` empty state; `Kelola Tampilan Tanggal` sheet restores individual/all dates and toggles `Sembunyikan kolom tanggal di kiri` (`keman_hide_timeline_rail_v1`).
  - Saving a new session on a hidden date auto-unhides it.

#### [MODIFY] [widget_test.dart](flutter_app/test/widget_test.dart) & [arrow_scores_input_test.dart](flutter_app/test/arrow_scores_input_test.dart)
- Keep all existing assertions passing and assert `Rata-rata: 8,00 / panah` on the saved session detail card in `Riwayat`.

#### CI Release & `main` Docs Sync (`/flutter-apk-release` + `/main-docs-sync`)
1. Commit & push strictly to **`feat/flutter-archery-tracker`** (`feat/archery-tracker-mvp` untouched).
2. Watch GitHub Actions CI until **`v1.1.1-apk`** publishes both `keman-tracker-v1.1.1-arm64-release.apk` and `keman-tracker-v1.1.1-debug.apk`.
3. Update `main` via Pull Request (`AGENTS.md`, `README.md`, **`docs/use-cases.md`** `UC-02` updated with daily timeline grouping, collapse/hide, and per-session avg, plus archived `docs/plans/riwayat_daily_timeline_plan.md`).

---

## Verification Plan

### Automated Tests
Run inside `flutter_app`:
```bash
/opt/flutter/bin/flutter analyze --no-pub
/opt/flutter/bin/flutter test --no-pub
```
Branch hygiene & release verification:
```bash
git ls-tree --name-only HEAD
gh release view v1.1.1-apk --repo adhikka/adhikka-keman-archery-tracker --json tagName,name,url,assets
```

### Manual Verification (Samsung Galaxy S26+ & Samsung DeX)
1. Install `keman-tracker-v1.1.1-arm64-release.apk` directly over `v1.1.0` on Galaxy S26+ and confirm existing sessions & theme preference stay intact.
2. Open **Riwayat**: confirm newest date is expanded with vertical brass timeline rail, older dates are collapsed, and every header shows Date, Bow, `DL`, Teknik, Jarak, Total, and Rata-rata/sesi.
3. Inspect child session cards: confirm **`Rata-rata: X,XX / panah`** appears beneath **`Total Skor (pts)`**, and verify mixed-distance rounds show an override pill (e.g., `25 m`).
4. Tap the **eye-off** icon on a date → test **`Urungkan`** SnackBar; hide again, restart the app, verify it stays hidden while KPI strip & `Grafik Tren Latihan` remain unaffected; restore it via **`Kelola Tampilan Tanggal`** and test **`Sembunyikan kolom tanggal di kiri`**.
5. Switch between **Gelap** and **Terang** themes and verify clean readability on both S26+ portrait and Samsung DeX (`≥ 900dp`).
