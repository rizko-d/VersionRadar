# VersionRadar — macOS Menu Bar Version Checker & Updater

[![Platform](https://img.shields.io/badge/platform-macOS%2014%2B%20(Apple%20Silicon)-000000?logo=apple)](https://github.com/rizko-d/VersionRadar)
[![SwiftUI](https://img.shields.io/badge/built%20with-SwiftUI-F05138?logo=swift&logoColor=white)](https://developer.apple.com/xcode/swiftui/)
[![License: MIT](https://img.shields.io/badge/License-MIT-green.svg)](LICENSE)
[![GitHub Issues](https://img.shields.io/github/issues/rizko-d/VersionRadar)](https://github.com/rizko-d/VersionRadar/issues)

A lightweight, native **macOS menu bar app** built with **SwiftUI** to automatically detect, monitor, scan for **CVEs & End-of-Life (EOL)** risks, update, and safely uninstall your local developer tools — **Node.js (LTS/Current)**, **npm**, **Python**, **pip**, **Homebrew** (formulae & casks), **Git**, **Go**, **Rust**, **pnpm**, **Yarn**, **Bun**, **Deno**, and any custom CLI tool — **100% locally with zero telemetry**.

## Screenshots

### Security Alerts (CVE & End-of-Life Scanner)
<p align="center">
  <img src="docs/screenshot-security-popover.png" alt="VersionRadar Menu Bar Security Alerts" width="420" />
</p>
<p align="center">
  <img src="docs/screenshot-security-dashboard.png" alt="VersionRadar Dashboard CVE & EOL Advisories" width="820" />
</p>

### Full Dashboard & Live Update Logs
<p align="center">
  <img src="docs/screenshot-dashboard.png" alt="VersionRadar Full Dashboard Window" width="820" />
</p>

### Safe Uninstall Confirmation (In-App & Terminal Fallback)
<p align="center">
  <img src="docs/screenshot-uninstall.png" alt="VersionRadar Uninstall Confirmation Dialog" width="560" />
</p>

### Auto-Detect Installed Tools
<p align="center">
  <img src="docs/screenshot-autodetect.png" alt="VersionRadar Auto-Detect Tools Sheet" width="600" />
</p>

## Why VersionRadar?

Keeping local runtimes, package managers, and CLI tools up to date — and free from known vulnerabilities — usually means juggling separate commands across `brew`, `npm`, `pip`, `rustup`, `nvm`, and security advisories. **VersionRadar** brings everything together in one native SwiftUI menu bar utility with auto-detection, **OSV.dev CVE & EOL scanning**, one-click updates, safe uninstalls with Terminal fallback, and real-time logs — running **100% locally** on your Mac without sending any personal data or telemetry.

## Features

- **Native macOS Menu Bar + Full Dashboard**: Lives unobtrusively in the menu bar with a live update count badge, plus an expandable Dashboard window for detailed inspection and live update logs.
- **Auto-Detect Installed Tools**: Automatically scans your Mac across:
  - Popular runtimes & CLIs in `PATH` (`Node.js`, `npm`, `Python`, `pip`, `Homebrew`, `Git`, `pnpm`, `Yarn`, `Bun`, `Deno`, `Go`, `Rust`, `Ruby`, `gh`, `uv`, `pipx`, `Poetry`, `Docker`, `Neovim`, `FFmpeg`, `jq`, `kubectl`, `Terraform`, `TypeScript`, AI CLIs, and more)
  - Global `npm` packages (`npm ls -g`)
  - Homebrew leaf formulae (`brew leaves`) & casks (`brew list --cask`)
- **One-Click Update & Copy Command**:
  - Smartly detects where each binary is installed (`Homebrew`, `nvm`, `fnm`, `Volta`, `pyenv`, `mise`, `npm global`, `~/.local/bin`, or macOS System) and picks the right update command.
  - Supports **Update** per tool or **Update All** sequentially so package manager locks don't collide.
  - Detects `PATH` shadowing if an update finishes without changing the active binary version.
- **Safe Uninstall with Terminal Fallback**:
  - Automatically detects the right uninstall command for Homebrew Formulae/Casks, global `npm` packages, PyPI, Cargo, Bun, and Deno — with an explicit confirmation dialog and live output log.
  - Commands requiring `sudo` or interactive confirmation (e.g. `/usr/local/bin` or Homebrew itself) safely open in **Terminal** instead of asking for passwords in-app.
  - Protects macOS system binaries (`/usr/bin`, SIP) from accidental removal and clearly separates **Remove from List Only** vs **Uninstall Now**.
- **Add Any Custom Tool**: Configure your own local version command (with optional regex), update command, and online version source:
  - Node.js Official (LTS / Current)
  - npm Registry
  - PyPI
  - Python Official (`endoflife.date`)
  - Homebrew Formula / Cask API
  - GitHub Latest Releases (with tag fallback)
  - Custom JSON API + dot key path
  - Custom Shell Command
- **CVE & End-of-Life (EOL) Security Scanner**:
  - Queries **OSV.dev** for known CVEs affecting installed packages (`npm`, `PyPI`, `Go stdlib`) and **endoflife.date** for End-of-Life runtimes (`Node.js`, `Python`, `Go`, `Ruby`, `PHP`, `Java`, `Bun`).
  - Highlights vulnerable or EOL tools with red security badges, prioritizes them at the top of your list, and displays CVE IDs, summaries, fixed versions, and advisory links in the Dashboard.
  - **100% local & privacy-first**: only public package names and version numbers are queried — no local paths, source code, or telemetry are ever sent.
- **Launch at Login & Preferred Terminal**: Native macOS `SMAppService` Launch at Login toggle, plus support for opening interactive/`sudo` update or uninstall commands in **Terminal.app** or **iTerm2**.
- **Inline Release Notes**: Preview GitHub release changelogs directly inside the Dashboard before updating.
- **Skip / Mute Version & Defer Major Updates**: Mute specific versions (`Skip vX.Y.Z`) or defer breaking major version upgrades per tool.
- **Background Checks & Notifications**: Optional periodic checks (Manual, 1h, 6h, 24h) with native macOS notifications.

## Requirements

- **macOS 14.0 (Sonoma)** or later (Apple Silicon `arm64`)
- **Xcode Command Line Tools** (`swiftc`) — full Xcode is not required

## Build & Run

```zsh
git clone https://github.com/rizko-d/VersionRadar.git
cd VersionRadar
chmod +x scripts/build_app.sh
./scripts/build_app.sh release
```

This compiles the binary and packages a self-signed `VersionRadar.app` bundle in the project root.

### Launch

```zsh
open VersionRadar.app
```

### Install to `/Applications`

```zsh
cp -R VersionRadar.app /Applications/
open /Applications/VersionRadar.app
```

## Project Structure

```text
VersionRadar/
├── Package.swift
├── Resources/
│   └── Info.plist
├── scripts/
│   └── build_app.sh              # Compiles with swiftc and packages VersionRadar.app
├── Sources/VersionRadar/
│   ├── VersionRadarApp.swift     # MenuBarExtra + Dashboard Window entry point
│   ├── Models/
│   │   ├── SemVer.swift          # Semantic version extraction & comparison
│   │   ├── ToolItem.swift        # Tool configuration & runtime state models
│   │   └── SecurityAdvisory.swift # CVE & EOL advisory models
│   ├── Services/
│   │   ├── ShellExecutor.swift   # Login zsh PATH resolution & streaming command runner
│   │   ├── VersionFetcher.swift  # Online version fetchers (npm, PyPI, Homebrew, GitHub, JSON)
│   │   ├── SecurityScanner.swift # OSV.dev CVE & endoflife.date EOL scanner
│   │   ├── ReleaseNotesService.swift # GitHub release changelog fetcher for inline previews
│   │   ├── LaunchAtLoginManager.swift # Native macOS SMAppService login item manager
│   │   ├── PresetCatalog.swift   # Built-in presets & smart update/uninstall resolver
│   │   ├── ToolDetector.swift    # Auto-scanner for PATH, Homebrew, and npm globals
│   │   └── NotificationManager.swift
│   ├── ViewModels/
│   │   └── ToolStore.swift       # Persistent tool store (Application Support) & update queue
│   └── Views/
│       ├── DesignSystem.swift    # Shared colors, chips, pills, and icons
│       ├── MenuBarPopoverView.swift
│       ├── ToolRowView.swift
│       ├── MainWindowView.swift
│       ├── ToolEditorSheet.swift
│       ├── UninstallSheet.swift
│       └── AutoDetectSheet.swift
└── Tests/
    ├── VerifyCore.swift          # SemVer & default tools verification
    ├── VerifyDetect.swift        # Auto-detection verification
    └── AuditAll.swift            # End-to-end audit for tracked tools
```

## Configuration Storage

Tracked tools are stored in:

```text
~/Library/Application Support/VersionRadar/tools.json
```

Preferences (auto-check interval and notification toggle) are stored in `UserDefaults`.

## Roadmap

### v1.1 — Core Experience & Polish
- [x] **Launch at Login**: Native toggle (`SMAppService`) to start VersionRadar automatically on macOS startup.
- [x] **Dashboard UI Redesign**: Bring the menu bar popover's refined card & pill design to the full Dashboard window.
- [x] **Inline Release Notes**: Preview GitHub release changelogs directly inside the app before updating.
- [x] **Skip / Mute Version**: Ignore specific versions or defer major breaking updates per tool.
- [x] **Open in Terminal Fallback**: Run interactive or `sudo`-required update commands directly in Terminal / iTerm.

### v1.2 — Distribution & Power Features
- [ ] **GitHub Releases & Homebrew Cask**: Prebuilt Universal (`.dmg`/`.zip`) releases for Apple Silicon & Intel, plus `brew install --cask`.
- [ ] **Import / Export Config**: Back up and sync `tools.json` across multiple Macs.
- [ ] **Deeper Version Manager Support**: First-class workflows for `nvm`, `fnm`, `Volta`, `pyenv`, `mise`, and `asdf` (including LTS channel locking).
- [ ] **Update History**: Persistent log of past updates and their exit status.

### v2.0 — Advanced & Ecosystem
- [ ] **Project-Aware Version Checks**: Read `.nvmrc`, `.node-version`, `.python-version`, and `mise.toml` in pinned project folders to flag mismatches.
- [ ] **Multi-Language UI (i18n)**: Switchable interface languages in Settings (English, Bahasa Indonesia, etc.).
- [ ] **Global Shortcut & Menu Bar Customization**: Configurable global hotkey and menu bar icon/badge styles.

## Reporting Bugs & Contributing

Found a bug, a broken update command, or want to request a new tool preset / feature?

- **Bug reports & feature requests:** Open an issue at https://github.com/rizko-d/VersionRadar/issues — include your macOS version, the tool name, and the update log output if applicable.
- **Pull requests:** Contributions, fixes, and new presets are welcome! Feel free to fork the repository and submit a pull request at https://github.com/rizko-d/VersionRadar/pulls.

## License

This project is licensed under the [MIT License](LICENSE).
