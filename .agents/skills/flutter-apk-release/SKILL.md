---
name: flutter-apk-release
description: >-
  Guides cutting and verifying a Flutter Android APK release for Keman Tracker
  (id.adhikka.keman.tracker) on feat/flutter-archery-tracker, including version bumps,
  offline --no-pub checks, CI monitoring, and GitHub Release verification. Use when
  bumping app versions, shipping an APK release, or verifying CI release artifacts
  (not for web/Docker releases or main docs-only PRs).
---

# Keman Tracker — Flutter APK Release Runbook

Follow this procedure when releasing a new Android APK version from `feat/flutter-archery-tracker`.

## 1. Pre-Flight Branch Check
Confirm the active branch and top-level directory tree before editing or releasing:
```bash
git branch --show-current
git ls-tree --name-only HEAD
```
Expected branch: `feat/flutter-archery-tracker`. Top-level entries must be strictly `.agents`, `.github`, `.gitignore`, `README.md`, and `flutter_app`.

## 2. Synchronize Version Metadata
Update all three version references together (incrementing both `versionName` and `versionCode` so Samsung Galaxy S26+ upgrades in-place without losing `SharedPreferences`):
1. `flutter_app/pubspec.yaml` → `version: <X.Y.Z>+<N>` (CI parses this automatically for tag `v<X.Y.Z>-apk`).
2. `flutter_app/lib/models/app_navigation.dart` → `appVersionName = '<X.Y.Z>'` and `appVersionLabel = '<X.Y.Z>+<N>'` (keeps Drawer and `Pengaturan & Data` version labels accurate).
3. `README.md` (on `feat/flutter-archery-tracker`) → release link `https://github.com/adhikka/adhikka-keman-archery-tracker/releases/tag/v<X.Y.Z>-apk`.

## 3. Offline Local Verification
Run inside `flutter_app/` (always pass `--no-pub` in offline remote VMs):
```bash
/opt/flutter/bin/flutter analyze --no-pub
/opt/flutter/bin/flutter test --no-pub
```
- Require **0 analyzer issues** and **100% passing tests** (including `412×915` Galaxy S26+ and `1280×800` DeX viewports in Dark & Light modes).
- If Flutter hangs on a startup lock, check for stale `dart`/`flutter` processes before re-running with `--no-pub`.

## 4. Commit, Push & Watch CI Build
```bash
git status -sb
git push origin feat/flutter-archery-tracker
```
Locate the newly triggered `Build Android APK (Keman Tracker)` run and watch it asynchronously (never poll in a loop):
```bash
gh run list --repo adhikka/adhikka-keman-archery-tracker --branch feat/flutter-archery-tracker --limit 1 --json databaseId,headSha,status,url
gh run watch <RUN_ID> --repo adhikka/adhikka-keman-archery-tracker --interval 15 --exit-status
```
- If CI fails, inspect logs via `gh run view <RUN_ID> --repo adhikka/adhikka-keman-archery-tracker --log-failed`.
- Never upload APK binaries directly from the VM to `uploads.github.com` (`HTTP 401`).

## 5. Verify GitHub Release Assets
Once CI exits `0`, verify both APKs exist and are uploaded:
```bash
gh release view v<X.Y.Z>-apk --repo adhikka/adhikka-keman-archery-tracker --json tagName,name,url,assets
```
Confirm both assets are present with `state: "uploaded"` and record sizes & SHA-256 digests:
- `keman-tracker-v<X.Y.Z>-arm64-release.apk` (recommended for Galaxy S26+)
- `keman-tracker-v<X.Y.Z>-debug.apk`

## 6. Post-Release Artifacts & Docs Sync
1. Update the user-facing URL artifact `Keman Tracker Releases.url.json` to `https://github.com/adhikka/adhikka-keman-archery-tracker/releases/tag/v<X.Y.Z>-apk`.
2. Update `walkthrough.md` with changed files, test counts, CI run ID, and verified APK SHA-256 digests.
3. Run the `main-docs-sync` skill to sync `AGENTS.md`, `README.md`, `docs/use-cases.md`, and any newly approved plan into `main` via PR.
