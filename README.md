# VersionRadar

A lightweight, native macOS menu bar app built with SwiftUI to monitor version updates for your local developer tools — Node.js, npm, Python, pip, Homebrew, Git, Go, Rust, pnpm, and any custom CLI tool — and update them in one click.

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
- **Add Any Custom Tool**: Configure your own local version command (with optional regex), update command, and online version source:
  - Node.js Official (LTS / Current)
  - npm Registry
  - PyPI
  - Python Official (`endoflife.date`)
  - Homebrew Formula / Cask API
  - GitHub Latest Releases (with tag fallback)
  - Custom JSON API + dot key path
  - Custom Shell Command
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
│   │   └── ToolItem.swift        # Tool configuration & runtime state models
│   ├── Services/
│   │   ├── ShellExecutor.swift   # Login zsh PATH resolution & streaming command runner
│   │   ├── VersionFetcher.swift  # Online version fetchers (npm, PyPI, Homebrew, GitHub, JSON)
│   │   ├── PresetCatalog.swift   # Built-in presets & smart update command resolver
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

## Reporting Bugs & Contributing

Found a bug, a broken update command, or want to request a new tool preset / feature?

- **Bug reports & feature requests:** Open an issue at https://github.com/rizko-d/VersionRadar/issues — include your macOS version, the tool name, and the update log output if applicable.
- **Pull requests:** Contributions, fixes, and new presets are welcome! Feel free to fork the repository and submit a pull request at https://github.com/rizko-d/VersionRadar/pulls.

## License

MIT
