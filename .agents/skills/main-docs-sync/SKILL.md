---
name: main-docs-sync
description: >-
  Runs the PR-based documentation sync workflow for Keman Tracker's main branch,
  updating AGENTS.md, README.md, docs/use-cases.md (Use Case Diagrams and Use Case
  Stories), and archived docs/plans/*.md. Use after shipping Flutter or Web features,
  architecture updates, version bumps, or rules/skills changes (not for editing
  Flutter or Web application source code).
---

# Keman Tracker — `main` Docs Sync Runbook

Because direct pushes to `main` return `HTTP 403` and `main` must contain zero platform source code, always sync documentation via a clean Pull Request.

## 1. Record Active Branch & Check Open PRs
Ensure the working tree is clean, record the current branch to restore at the end, and check whether a docs sync PR is already open:
```bash
git status -sb
git branch --show-current
gh pr list --repo adhikka/adhikka-keman-archery-tracker --state open --json number,headRefName,title,url
```
- If a related `docs/sync-main-*` PR is already open and unmerged, check out and update that branch instead of creating conflicting PRs.

## 2. Create Clean Branch from `origin/main` (if no open docs PR)
```bash
git fetch origin main
git checkout -b docs/sync-main-<short-slug> origin/main
```

## 3. Update Core Docs, Use Cases & Archived Plans
1. **`AGENTS.md`:** Sync versions, module/file inventory, `.agents/rules/` & `.agents/skills/` lists, test files, and CI release tag.
2. **`README.md`:** Update latest APK release URL, document index (including `docs/use-cases.md`), and archived plan links.
3. **`docs/use-cases.md` (Use Case Diagrams & Stories):**
   - Whenever a user-facing feature, tab/navigation flow, data contract, or security boundary is added or changed, update:
     - The **System Use Case Diagram** (`flowchart LR` with actor nodes and `subgraph` system boundaries) and any relevant **Sequence Diagram** (`sequenceDiagram`).
     - The corresponding **Use Case Story (`UC-XX`)** with *Aktor*, *Prasyarat*, *Alur Utama*, *Alternatif / Error*, and *Kriteria Penerimaan*.
   - Mermaid hygiene: use only GitHub- & Antigravity-supported diagram types (`flowchart LR`/`TD`, `sequenceDiagram`), quote node labels containing parentheses/brackets/slashes (`id["Label (Detail)"]`), and avoid HTML tags inside Mermaid labels.
4. **Archived Plans (`docs/plans/<plan_name>.md`):** Strip any `file:///home/antigravity/...` or `/home/antigravity/...` paths to repo-relative links, then verify zero leaks:
```bash
! rg -n "file:///home/antigravity|/home/antigravity" docs/
```

## 4. Verify `main` Tree Hygiene
Before committing, confirm zero platform source code exists on the branch:
```bash
git ls-tree --name-only HEAD
```
Allowed top-level entries on `main`: `.env.example`, `.gitignore`, `AGENTS.md`, `README.md`, `docs`, and optionally `.agents`. Never commit `flutter_app/`, `public/`, `server/`, `data/`, or `package.json`.

## 5. Push, Open/Update PR & Restore Original Branch
```bash
git add AGENTS.md README.md docs/
git commit -m "docs: sync AGENTS.md, use cases, and docs for <summary>"
git push -u origin docs/sync-main-<short-slug>
gh pr create --repo adhikka/adhikka-keman-archery-tracker --base main --head docs/sync-main-<short-slug> --title "docs: <title>" --body "<summary>"
git checkout <ORIGINAL_BRANCH>
```
- Leave the PR open for user review and merge.
- Update the user-facing URL artifact `Sync main docs PR.url.json` to the active PR URL.
- Confirm `git status -sb` is clean back on `<ORIGINAL_BRANCH>`.
