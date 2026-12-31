---
trigger: glob
globs: "flutter_app/**/*.dart, flutter_app/pubspec.yaml"
description: "Keman Tracker Flutter 3.50 material_ui imports, M3 KemanPalette theming, Galaxy S26+/DeX layout safety, and offline --no-pub verification."
---

# Keman Tracker — Flutter Conventions & Guardrails

## Imports & Dependencies
- Import `package:material_ui/material_ui.dart` instead of `package:flutter/material.dart`.
- Only import `package:flutter/services.dart` when using symbols not re-exported by `material_ui.dart` (such as `HapticFeedback`, `SystemUiOverlayStyle`, `TextInputFormatter`, `rootBundle`, or `LogicalKeyboardKey`); remove redundant imports to satisfy `unnecessary_import`.
- Do not add new external dependencies to `flutter_app/pubspec.yaml` without explicit approval. Build custom charts and controls with pure Flutter (`CustomPainter`, Material 3 widgets).

## Material Design 3 & Dark/Light Theming
- Never hardcode raw dark hex colors (`KemanColors.*` or `Color(0x...)`) in widgets or `CustomPainter`s. Always read `KemanPalette.of(context)` so both **Dark (Warm Obsidian & Ottoman Brass)** and **Light (Warm Parchment & Deep Bronze)** remain WCAG AA legible.
- Pass `palette` into custom painters and compare `oldDelegate.palette != palette` inside `shouldRepaint`.
- Keep all Material 3 theme keys modern (`CardThemeData`, `DialogThemeData`, `WidgetStateProperty` instead of deprecated `MaterialStateProperty`).

## Responsive Layout (Galaxy S26+ & Samsung DeX)
- Target **Samsung Galaxy S26+** (`412×915` portrait, one-handed bottom `NavigationBar`) and **Samsung DeX** (`≥ 900dp`, left `NavigationRail` + 2-column layouts).
- Always set `isExpanded: true` and `TextOverflow.ellipsis` on `DropdownButtonFormField` items to prevent narrow-viewport overflow.
- Preserve bottom scroll clearance on mobile forms so primary buttons (`Simpan Sesi`) never sit hidden behind floating `SnackBar`s.
- Preserve form and AI tab state across tab switches using `IndexedStack`, and guard `BuildContext` reads after `await` with `if (!mounted) return;`.

## Domain & Security Invariants
- Keep Android Package ID `id.adhikka.keman.tracker` and increment both `versionName` and `versionCode` (e.g., `1.1.0+3`) for seamless in-place upgrades without losing `SharedPreferences` data.
- Keep the 10-column RFC 4180 CSV schema and idempotent `sanitizeTrackerCsv()` backward-compatible with legacy 4-row CSVs (`arrow_1..arrow_n` optional on import).
- Always display `"Pastikan catatan log sudah disanitasi sebelum diekspor."` in export/import and AI Insight areas.
- Never embed `GEMINI_API_KEY`, tokens, or credentials in the Flutter codebase or APK; allow only `https://` remote AI endpoints.

## Offline VM Verification
- Always pass `--no-pub` when running Flutter commands in restricted remote VMs (bare `flutter analyze` / `flutter test` can hang on `pub.dev`):
  - `/opt/flutter/bin/flutter analyze --no-pub`
  - `/opt/flutter/bin/flutter test --no-pub`
- Verify widget tests pass with zero overflow on both `412×915` (Galaxy S26+) and `1280×800` (DeX) viewports in Dark and Light themes.
