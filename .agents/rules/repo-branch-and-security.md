---
trigger: model_decision
description: "Use when committing, pushing, opening PRs, releasing APKs, or managing branches, docs sync, or credentials in adhikka/adhikka-keman-archery-tracker."
---

# Keman Tracker — 3-Branch Isolation, CI Release & Security Rules

## Strict 3-Branch Separation
- **`feat/flutter-archery-tracker`**: Flutter Android app (`flutter_app/`), `.github/workflows/build-apk.yml`, `.agents/`, `.gitignore`, and Flutter `README.md` only. Never mix Web/Node files here.
- **`feat/archery-tracker-mvp`**: Web frontend (`public/`), Node.js/Docker backend (`server/`, `Dockerfile`), `data/`, `test/`, `package.json`, `.env.example`, `.agents/`, `.gitignore`, and Web `README.md` only. Never mix Flutter files here.
- **`main`**: `AGENTS.md`, `README.md`, `docs/plans/*.md`, `.env.example`, `.gitignore`, and shared `.agents/` config only — zero platform source code.
- Before pushing any branch, run `git ls-tree --name-only HEAD` to confirm no cross-branch files leaked in.

## Git, PRs & GitHub Releases in Remote VMs
- **Never push directly to `main`** (returns `HTTP 403`). Always branch `docs/*` from `origin/main`, push the branch, and open a Pull Request via `gh pr create --base main` for user review/merge.
- **Never run `gh auth setup-git`** inside this remote VM (it overrides the working credential helper and breaks HTTPS pushes).
- **Never upload APK binaries directly from the VM** to `uploads.github.com` (`HTTP 401`). Let `.github/workflows/build-apk.yml` build and publish `v<version>-apk` automatically from `flutter_app/pubspec.yaml`, then verify assets via `gh release view`.

## Secrets & Path Hygiene
- Never commit `GEMINI_API_KEY`, `.env`, API tokens, passwords, IP/host details, or VM-local paths (`/home/antigravity/...`) into tracked code, APKs, or archived `docs/plans/*.md` files.
