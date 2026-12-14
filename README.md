<p align="center">
  <img src="Assets/MolerIcon3D.png" width="144" height="144" alt="Moler 3D App Icon" />
</p>

<h1 align="center">Moler</h1>

<p align="center">
  <strong>A clean, modern, visual-first native macOS GUI for <a href="https://github.com/tw93/mole">Mole</a> — built as an open-source replacement for CleanMyMac.</strong>
</p>

<p align="center">
  Universal macOS App (Apple Silicon <code>arm64</code> + Intel <code>x86_64</code>) · Native SwiftUI · Centralized Design Token System
</p>

<p align="center">
  <a href="https://sinaghodsi93.github.io/moler/"><strong>Website &amp; Download</strong></a> ·
  <a href="https://github.com/sinaghodsi93/moler/releases/latest"><strong>Latest Release</strong></a> ·
  <a href="https://github.com/tw93/mole"><strong>Powered by Mole</strong></a>
</p>

---

![Moler Smart Care welcome screen with sample data](docs/assets/00-welcome.webp)

## Highlights

- **Smart Care** guides you through a read-only scan, shows what it found and lets you review the cleanup scope before you confirm.
- **Illustrated workspaces** give Smart Care, Cleanup and Space Lens their own scenes, with static artwork to keep rendering light.
- **Scan access** starts with user caches and logs in Cleanup when Full Disk Access is off. Smart Care and Installers & Builds also skip Desktop, Documents, Downloads and private app containers by default. Select **Include private app data and personal folders** for a broader scan this session. [macOS may ask again after you quit](https://developer.apple.com/videos/play/wwdc2023/10053/).
- **System Junk (`mo clean`)**: 3-step visual workflow (`Dry-Run Scan → Review & Protect → Clean Safely`), interactive clickable **Donut Chart** breakdown, per-item size bars, Reveal in Finder, one-click Whitelist Protection, and external drive cleaning.
- **Performance & Maintenance (`mo optimize`)**: Visual task matrix + 2-column card grid for all 19 safe macOS maintenance tasks with persistent Enable/Skip switches synced to `~/.config/mole/whitelist_optimize`.
- **Applications (`mo uninstall` & `mo slim`)**:
  - **Uninstaller**: Real macOS app icons, Homebrew vs Standard badges, data removal modes, live leftover discovery before uninstalling, and safe macOS Trash routing by default.
  - **Universal App Slimmer**: Strips unused Intel (`x86_64`) slices from universal apps on Apple Silicon with strict code signing & Gatekeeper verification (originals safely moved to Trash).
- **Space Lens (`mo analyze`)**: Interactive **2D Visual Treemap** — click any colored folder tile to zoom in, navigate via clickable breadcrumbs, and inspect the Largest Files spotlight.
- **Dev & Installers (`mo installer` & `mo purge`)**: Segmented visual breakdowns for leftover `.dmg`/`.pkg`/`.iso`/`.zip` installers and rebuildable developer folders (`node_modules`, `target`, `.build`, `dist`, `venv`, `.next`, `Pods`, etc.).
- **System Health (`mo status --watch`) & Menu Bar Monitor**: Live 2-second streaming telemetry with CPU live area chart & per-core bars, Memory Composition Donut Chart, Storage/SMART bars, Dual RX/TX Network chart, Battery ring gauge, Bluetooth peripherals, and Top Processes bars.
- **Protection & History**: Lifetime Reclaimed banner, Cleanup History (`mo history`), and 73-item Whitelist Manager (`~/.config/mole/whitelist`).
- **Settings (`⌘,`)**: Launch at Login (`SMAppService`), toggle Menu Bar Monitor & customize its live metric, Light/Dark/System theme, telemetry refresh interval, safety defaults, **Touch ID for `sudo`** (`mo touchid`), Full Disk Access helper, and Mole CLI updates.

---

## Install (No Terminal or Homebrew Required)

1. Download **`Moler-1.0.10-universal.dmg`** from [GitHub Releases](https://github.com/sinaghodsi93/moler/releases/latest).
2. Open the DMG and drag **Moler.app** into **Applications**.
3. Open **Moler** from Applications or Spotlight.

> **Built-in Universal Mole Engine:** Moler ships with a self-contained Universal (`arm64` + `x86_64`) Mole `v1.76.0` engine inside the app bundle, and can also automatically install or update Mole in one click from Settings — zero Homebrew or Terminal commands required.

### First-Time macOS Security Prompt

Because Moler is free open-source software without a paid Apple Developer ID notarization certificate, macOS may ask you to confirm opening it once:

1. Open **Moler** once, then close the macOS alert.
2. Open **System Settings → Privacy & Security**.
3. Scroll down to **Security** and click **Open Anyway** next to **Moler**.
4. Confirm with your password or Touch ID — macOS will open Moler normally from then on.

## Requirements

- **macOS 14.0 (Sonoma) or later** (Apple Silicon & Intel Macs supported)

---

## Build, Package & Install from Source

```bash
# 1. Build Universal Moler.app (arm64 + x86_64) with bundled Universal Mole engine
./Scripts/build-app.sh

# 2. Package drag-to-install Universal DMG into ~/Downloads/Moler-1.0.10-universal.dmg
./Scripts/package-dmg.sh

# 3. Install Moler.app into /Applications and register with LaunchServices
./Scripts/install-app.sh
```

---

## Design System Architecture

Every screen, card, spacing, radius, color, typography token, chart, and motion curve is driven by a single centralized Design Token layer:
- [`Sources/Moler/DesignSystem/DesignTokens.swift`](Sources/Moler/DesignSystem/DesignTokens.swift) — `DS.Space`, `DS.Radius`, `DS.Size`, `DS.Font`, `DS.Colors`, `DS.Surface`, `DS.Motion`, `DS.Format`
- [`Sources/Moler/DesignSystem/VisualComponents.swift`](Sources/Moler/DesignSystem/VisualComponents.swift) — `DSTokenCard`, `DSPageHeader`, `DSFlowStepRibbon`, `DSVisualRingGauge`, `DSScanRadarPulse`, `DSDonutChartView`, `DSSegmentedStorageBar`, `DSLiveAreaChart`, `DSVisualTreemapView`

---

## Credits & License

- Powered by the open-source [Mole CLI (`tw93/mole`)](https://github.com/tw93/mole).
- Licensed under the [GNU General Public License v3.0 (GPL-3.0-or-later)](LICENSE), matching Mole CLI.
