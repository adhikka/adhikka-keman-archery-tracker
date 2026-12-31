---
trigger: model_decision
description: "Use when proposing, comparing, or designing new Flutter UI layouts, navigation flows, or visual features for Keman Tracker."
---

# Keman Tracker — Visual UI Design & Proposal Workflow

- When asked to propose or compare new Flutter UI layouts, screens, or visual features (such as navigation changes or `Riwayat` grouping), generate **edge-to-edge Material Design 3 UI mockups** via `generate_image` **without surrounding phone, tablet, or monitor frames**.
- Style mockups with Keman Tracker's actual warm obsidian & Ottoman brass dark palette (`#11110F` canvas, `#191815` cards, `#22211C` elevated controls, `#ECE8DF` text, `#D4A259` accent) and authentic Indonesian UI labels (`Catat`, `Riwayat`, `AI Insight`, `Pengaturan & Data`, `Grafik Tren Latihan`, `Pilih Tanggal`).
- Use lowercase underscored `ImageName` values of **at most 3 words** (e.g., `riwayat_group_accordion`).
- Collect mockups in a user-facing comparison markdown artifact listing strengths, tradeoffs, and edge cases, and wait for explicit user approval (via `/grill-me` or `/plan`) before modifying Flutter source code or bumping `pubspec.yaml`.
