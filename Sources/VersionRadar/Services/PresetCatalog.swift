import Foundation

enum PresetCatalog {
    static let defaultTools: [ToolItem] = [
        ToolItem(
            name: "Node.js (LTS)",
            symbolName: "hexagon.fill",
            category: "Runtime",
            localCommand: "node -v",
            sourceKind: .nodeLTS,
            updateCommand: "auto",
            releaseNotesURL: "https://nodejs.org/en/about/previous-releases"
        ),
        ToolItem(
            name: "npm",
            symbolName: "shippingbox.fill",
            category: "Package Manager",
            localCommand: "npm -v",
            sourceKind: .npmRegistry,
            sourceParam: "npm",
            updateCommand: "npm install -g npm@latest",
            releaseNotesURL: "https://github.com/npm/cli/releases"
        ),
        ToolItem(
            name: "Python",
            symbolName: "chevron.left.forwardslash.chevron.right",
            category: "Runtime",
            localCommand: "python3 --version",
            sourceKind: .pythonOfficial,
            updateCommand: "auto",
            releaseNotesURL: "https://www.python.org/downloads/macos/"
        ),
        ToolItem(
            name: "pip",
            symbolName: "cube.box.fill",
            category: "Package Manager",
            localCommand: "python3 -m pip --version",
            sourceKind: .pypi,
            sourceParam: "pip",
            updateCommand: "auto",
            releaseNotesURL: "https://pip.pypa.io/en/stable/news/"
        ),
        ToolItem(
            name: "Homebrew",
            symbolName: "mug.fill",
            category: "Package Manager",
            localCommand: "brew --version",
            sourceKind: .githubRelease,
            sourceParam: "Homebrew/brew",
            updateCommand: "brew update && brew upgrade",
            releaseNotesURL: "https://github.com/Homebrew/brew/releases"
        ),
        ToolItem(
            name: "Git",
            symbolName: "arrow.triangle.branch",
            category: "CLI Tool",
            localCommand: "git --version",
            sourceKind: .homebrewFormula,
            sourceParam: "git",
            updateCommand: "auto",
            releaseNotesURL: "https://github.com/git/git/releases"
        )
    ]

    static let additionalPresets: [ToolItem] = [
        ToolItem(
            name: "Node.js (Current)",
            symbolName: "hexagon",
            category: "Runtime",
            localCommand: "node -v",
            sourceKind: .nodeCurrent,
            updateCommand: "auto",
            releaseNotesURL: "https://nodejs.org/en/blog/release"
        ),
        ToolItem(
            name: "pnpm",
            symbolName: "shippingbox",
            category: "Package Manager",
            localCommand: "pnpm --version",
            sourceKind: .npmRegistry,
            sourceParam: "pnpm",
            updateCommand: "npm install -g pnpm@latest",
            releaseNotesURL: "https://github.com/pnpm/pnpm/releases"
        ),
        ToolItem(
            name: "Yarn",
            symbolName: "shippingbox",
            category: "Package Manager",
            localCommand: "yarn --version",
            sourceKind: .npmRegistry,
            sourceParam: "yarn",
            updateCommand: "npm install -g yarn@latest",
            releaseNotesURL: "https://github.com/yarnpkg/berry/releases"
        ),
        ToolItem(
            name: "Bun",
            symbolName: "hare.fill",
            category: "Runtime",
            localCommand: "bun --version",
            sourceKind: .homebrewFormula,
            sourceParam: "bun",
            updateCommand: "bun upgrade",
            releaseNotesURL: "https://github.com/oven-sh/bun/releases"
        ),
        ToolItem(
            name: "Deno",
            symbolName: "bolt.fill",
            category: "Runtime",
            localCommand: "deno --version",
            sourceKind: .homebrewFormula,
            sourceParam: "deno",
            updateCommand: "deno upgrade",
            releaseNotesURL: "https://github.com/denoland/deno/releases"
        ),
        ToolItem(
            name: "uv",
            symbolName: "sparkles",
            category: "Package Manager",
            localCommand: "uv --version",
            sourceKind: .pypi,
            sourceParam: "uv",
            updateCommand: "brew upgrade uv",
            releaseNotesURL: "https://github.com/astral-sh/uv/releases"
        ),
        ToolItem(
            name: "Go",
            symbolName: "cpu",
            category: "Runtime",
            localCommand: "go version",
            sourceKind: .homebrewFormula,
            sourceParam: "go",
            updateCommand: "brew upgrade go",
            releaseNotesURL: "https://go.dev/doc/devel/release"
        ),
        ToolItem(
            name: "Rust (rustc)",
            symbolName: "gearshape.2.fill",
            category: "Runtime",
            localCommand: "rustc --version",
            sourceKind: .homebrewFormula,
            sourceParam: "rust",
            updateCommand: "auto",
            releaseNotesURL: "https://github.com/rust-lang/rust/releases"
        ),
        ToolItem(
            name: "Ruby",
            symbolName: "diamond.fill",
            category: "Runtime",
            localCommand: "ruby --version",
            sourceKind: .homebrewFormula,
            sourceParam: "ruby",
            updateCommand: "brew upgrade ruby",
            releaseNotesURL: "https://www.ruby-lang.org/en/downloads/releases/"
        ),
        ToolItem(
            name: "GitHub CLI (gh)",
            symbolName: "terminal.fill",
            category: "CLI Tool",
            localCommand: "gh --version",
            sourceKind: .homebrewFormula,
            sourceParam: "gh",
            updateCommand: "brew upgrade gh",
            releaseNotesURL: "https://github.com/cli/cli/releases"
        ),
        ToolItem(
            name: "Docker CLI",
            symbolName: "cube.fill",
            category: "CLI Tool",
            localCommand: "docker --version",
            sourceKind: .homebrewFormula,
            sourceParam: "docker",
            updateCommand: "brew upgrade docker",
            releaseNotesURL: "https://docs.docker.com/desktop/release-notes/"
        ),
        ToolItem(
            name: "Neovim",
            symbolName: "doc.text.fill",
            category: "CLI Tool",
            localCommand: "nvim --version",
            sourceKind: .homebrewFormula,
            sourceParam: "neovim",
            updateCommand: "brew upgrade neovim",
            releaseNotesURL: "https://github.com/neovim/neovim/releases"
        ),
        ToolItem(
            name: "TypeScript (tsc)",
            symbolName: "curlybraces",
            category: "CLI Tool",
            localCommand: "tsc --version",
            sourceKind: .npmRegistry,
            sourceParam: "typescript",
            updateCommand: "npm install -g typescript@latest",
            releaseNotesURL: "https://github.com/microsoft/TypeScript/releases"
        ),
        ToolItem(
            name: "Claude Code",
            symbolName: "wand.and.stars",
            category: "AI CLI",
            localCommand: "claude --version",
            sourceKind: .npmRegistry,
            sourceParam: "@anthropic-ai/claude-code",
            updateCommand: "npm install -g @anthropic-ai/claude-code@latest",
            releaseNotesURL: "https://www.npmjs.com/package/@anthropic-ai/claude-code"
        ),
        ToolItem(
            name: "Gemini CLI",
            symbolName: "sparkles",
            category: "AI CLI",
            localCommand: "gemini --version",
            sourceKind: .npmRegistry,
            sourceParam: "@google/gemini-cli",
            updateCommand: "npm install -g @google/gemini-cli@latest",
            releaseNotesURL: "https://github.com/google-gemini/gemini-cli/releases"
        ),
        ToolItem(
            name: "Codex CLI",
            symbolName: "wand.and.stars",
            category: "AI CLI",
            localCommand: "codex --version",
            sourceKind: .npmRegistry,
            sourceParam: "@openai/codex",
            updateCommand: "npm install -g @openai/codex@latest",
            releaseNotesURL: "https://github.com/openai/codex/releases"
        ),
        ToolItem(
            name: "Vercel CLI",
            symbolName: "triangle.fill",
            category: "CLI Tool",
            localCommand: "vercel --version",
            sourceKind: .npmRegistry,
            sourceParam: "vercel",
            updateCommand: "npm install -g vercel@latest",
            releaseNotesURL: "https://github.com/vercel/vercel/releases"
        ),
        ToolItem(
            name: "Firebase CLI",
            symbolName: "flame.fill",
            category: "CLI Tool",
            localCommand: "firebase --version",
            sourceKind: .npmRegistry,
            sourceParam: "firebase-tools",
            updateCommand: "npm install -g firebase-tools@latest",
            releaseNotesURL: "https://github.com/firebase/firebase-tools/releases"
        ),
        ToolItem(
            name: "Wrangler",
            symbolName: "cloud.fill",
            category: "CLI Tool",
            localCommand: "wrangler --version",
            sourceKind: .npmRegistry,
            sourceParam: "wrangler",
            updateCommand: "npm install -g wrangler@latest",
            releaseNotesURL: "https://github.com/cloudflare/workers-sdk/releases"
        ),
        ToolItem(
            name: "pipx",
            symbolName: "cube.box",
            category: "Package Manager",
            localCommand: "pipx --version",
            sourceKind: .pypi,
            sourceParam: "pipx",
            updateCommand: "auto",
            releaseNotesURL: "https://github.com/pypa/pipx/releases"
        ),
        ToolItem(
            name: "Poetry",
            symbolName: "book.closed.fill",
            category: "Package Manager",
            localCommand: "poetry --version",
            sourceKind: .pypi,
            sourceParam: "poetry",
            updateCommand: "poetry self update",
            releaseNotesURL: "https://github.com/python-poetry/poetry/releases"
        ),
        ToolItem(
            name: "Java (OpenJDK)",
            symbolName: "cup.and.saucer.fill",
            category: "Runtime",
            localCommand: "java -version",
            sourceKind: .homebrewFormula,
            sourceParam: "openjdk",
            updateCommand: "brew upgrade openjdk",
            releaseNotesURL: "https://jdk.java.net/"
        ),
        ToolItem(
            name: "PHP",
            symbolName: "chevron.left.forwardslash.chevron.right",
            category: "Runtime",
            localCommand: "php -v",
            sourceKind: .homebrewFormula,
            sourceParam: "php",
            updateCommand: "brew upgrade php",
            releaseNotesURL: "https://www.php.net/releases/"
        ),
        ToolItem(
            name: "Composer",
            symbolName: "music.note.list",
            category: "Package Manager",
            localCommand: "composer --version",
            sourceKind: .homebrewFormula,
            sourceParam: "composer",
            updateCommand: "brew upgrade composer",
            releaseNotesURL: "https://github.com/composer/composer/releases"
        ),
        ToolItem(
            name: "kubectl",
            symbolName: "helm",
            category: "CLI Tool",
            localCommand: "kubectl version --client",
            sourceKind: .homebrewFormula,
            sourceParam: "kubernetes-cli",
            updateCommand: "brew upgrade kubernetes-cli",
            releaseNotesURL: "https://github.com/kubernetes/kubernetes/releases"
        ),
        ToolItem(
            name: "Terraform",
            symbolName: "square.stack.3d.up.fill",
            category: "CLI Tool",
            localCommand: "terraform version",
            sourceKind: .githubRelease,
            sourceParam: "hashicorp/terraform",
            updateCommand: "brew upgrade hashicorp/tap/terraform",
            releaseNotesURL: "https://github.com/hashicorp/terraform/releases"
        ),
        ToolItem(
            name: "FFmpeg",
            symbolName: "film.fill",
            category: "CLI Tool",
            localCommand: "ffmpeg -version",
            sourceKind: .homebrewFormula,
            sourceParam: "ffmpeg",
            updateCommand: "brew upgrade ffmpeg",
            releaseNotesURL: "https://ffmpeg.org/download.html"
        ),
        ToolItem(
            name: "CMake",
            symbolName: "hammer.fill",
            category: "CLI Tool",
            localCommand: "cmake --version",
            sourceKind: .homebrewFormula,
            sourceParam: "cmake",
            updateCommand: "brew upgrade cmake",
            releaseNotesURL: "https://cmake.org/download/"
        ),
        ToolItem(
            name: "jq",
            symbolName: "curlybraces.square",
            category: "CLI Tool",
            localCommand: "jq --version",
            sourceKind: .homebrewFormula,
            sourceParam: "jq",
            updateCommand: "brew upgrade jq",
            releaseNotesURL: "https://github.com/jqlang/jq/releases"
        )
    ]

    static var allPresets: [ToolItem] {
        defaultTools + additionalPresets
    }

    static func resolveSmartUpdateCommand(
        for tool: ToolItem,
        installHint: String?,
        binaryPath: String?,
        installedVersion: String? = nil,
        latestVersion: String? = nil
    ) -> String {
        let configured = tool.updateCommand.trimmingCharacters(in: .whitespacesAndNewlines)
        let hint = installHint ?? ""
        let cellarFormula = homebrewFormulaName(from: binaryPath)

        if !configured.isEmpty && configured.lowercased() != "auto" {
            // System binaries (/usr/bin) aren't managed by Homebrew – install a brew copy instead of upgrading.
            if hint == "macOS System", configured.hasPrefix("brew upgrade ") {
                return "brew install " + configured.dropFirst("brew upgrade ".count)
            }
            // If rustc is installed via Homebrew instead of rustup, use brew upgrade.
            if hint == "Homebrew", configured == "rustup update", let cellarFormula {
                return "brew upgrade \(cellarFormula)"
            }
            return configured
        }

        let lowerName = tool.name.lowercased()

        if lowerName.contains("node") {
            switch hint {
            case "Homebrew": return "brew upgrade \(cellarFormula ?? "node")"
            case "nvm": return "zsh -ic 'nvm install --lts --reinstall-packages-from=current'"
            case "fnm": return "fnm install --lts"
            case "Volta": return "volta install node@lts"
            case "mise": return "mise use -g node@lts"
            default:
                return "brew upgrade node || brew install node"
            }
        }

        if lowerName == "python" || lowerName.hasPrefix("python ") {
            switch hint {
            case "Homebrew":
                if let inst = installedVersion, let lat = latestVersion,
                   majorMinor(inst) != majorMinor(lat) {
                    return "brew install python"
                }
                if let cellarFormula {
                    return "brew upgrade \(cellarFormula)"
                }
                return "brew install python"
            case "pyenv": return "pyenv install --list | grep -E '^\\s*3\\.[0-9]+\\.[0-9]+$' | tail -1 | xargs pyenv install"
            case "mise": return "mise use -g python@latest"
            default: return "brew install python"
            }
        }

        if lowerName == "pip" {
            if hint == "Homebrew" || (binaryPath?.contains("/opt/homebrew/") == true) {
                return "python3 -m pip install --upgrade --ignore-installed --break-system-packages pip"
            }
            return "python3 -m pip install --upgrade pip"
        }

        if lowerName.contains("rust") {
            if hint == "Homebrew" { return "brew upgrade \(cellarFormula ?? "rust")" }
            return "rustup update"
        }

        if lowerName == "git" {
            if hint == "Homebrew" { return "brew upgrade \(cellarFormula ?? "git")" }
            if hint == "macOS System" { return "brew install git" }
            return "brew upgrade git"
        }

        // Any tool installed via Homebrew Cellar (e.g. pipx, uv, poetry, deno, bun) should upgrade via Homebrew
        if hint == "Homebrew", let cellarFormula {
            return "brew upgrade \(cellarFormula)"
        }
        if hint == "Homebrew", tool.sourceKind == .homebrewFormula, !tool.sourceParam.isEmpty {
            return "brew upgrade \(tool.sourceParam)"
        }
        if tool.sourceKind == .npmRegistry, !tool.sourceParam.isEmpty {
            return "npm install -g \(tool.sourceParam)@latest"
        }
        if tool.sourceKind == .pypi, !tool.sourceParam.isEmpty {
            return "python3 -m pip install --upgrade \(tool.sourceParam)"
        }
        if tool.sourceKind == .homebrewFormula, !tool.sourceParam.isEmpty {
            return "brew upgrade \(tool.sourceParam)"
        }
        if tool.sourceKind == .homebrewCask, !tool.sourceParam.isEmpty {
            return "brew upgrade --cask \(tool.sourceParam)"
        }
        return ""
    }

    static func resolveUninstallPlan(
        for tool: ToolItem,
        installHint: String?,
        binaryPath: String?
    ) -> UninstallPlan {
        let configured = tool.uninstallCommand.trimmingCharacters(in: .whitespacesAndNewlines)
        let hint = installHint ?? ""
        let lowerName = tool.name.lowercased()
        let cellarFormula = homebrewFormulaName(from: binaryPath)

        // System binaries under /usr/bin are protected by macOS SIP and must not be uninstalled.
        if hint == "macOS System" || (binaryPath?.hasPrefix("/usr/bin/") == true) {
            return UninstallPlan(
                command: "",
                requiresTerminal: false,
                isBlockedSystemBinary: true,
                cautionNote: "This binary is built into macOS (/usr/bin) and protected by System Integrity Protection (SIP). It cannot be uninstalled."
            )
        }

        if !configured.isEmpty && configured.lowercased() != "auto" {
            let needsTerminal = configured.contains("sudo ")
            return UninstallPlan(
                command: configured,
                requiresTerminal: needsTerminal,
                isBlockedSystemBinary: false,
                cautionNote: needsTerminal ? "This command uses sudo and will open in Terminal so macOS can securely prompt for your password." : nil
            )
        }

        // Homebrew itself uses an official interactive uninstall script
        if lowerName == "homebrew" || binaryPath?.hasSuffix("/brew") == true {
            return UninstallPlan(
                command: #"/bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/uninstall.sh)""#,
                requiresTerminal: true,
                isBlockedSystemBinary: false,
                cautionNote: "Uninstalling Homebrew removes Homebrew and its managed packages. Because it requires confirmation and sudo, it runs in Terminal."
            )
        }

        if lowerName == "pip" {
            return UninstallPlan(
                command: "",
                requiresTerminal: false,
                isBlockedSystemBinary: false,
                cautionNote: "pip is bundled with your Python installation. Uninstall Python or manage pip inside a virtual environment instead."
            )
        }

        if lowerName == "npm" {
            return UninstallPlan(
                command: "",
                requiresTerminal: false,
                isBlockedSystemBinary: false,
                cautionNote: "npm is bundled with Node.js. Removing npm alone can break Node.js workflows — uninstall Node.js if you want to remove both."
            )
        }

        // Homebrew Cask
        if hint == "Homebrew Cask" || tool.sourceKind == .homebrewCask {
            let token = !tool.sourceParam.isEmpty ? tool.sourceParam : tool.name.lowercased()
            return UninstallPlan(
                command: "brew uninstall --cask \(token)",
                requiresTerminal: false,
                isBlockedSystemBinary: false,
                cautionNote: "Some .pkg-based casks may request administrator privileges. If in-app uninstall fails, use Open in Terminal."
            )
        }

        // Homebrew Formula (Cellar)
        if hint == "Homebrew", let cellarFormula {
            let isCore = lowerName.contains("node") || lowerName.hasPrefix("python") || lowerName == "git"
            let note = isCore
                ? "Core runtime/tool. Homebrew will safely refuse to uninstall if other installed formulae still depend on \(cellarFormula)."
                : nil
            return UninstallPlan(
                command: "brew uninstall \(cellarFormula)",
                requiresTerminal: false,
                isBlockedSystemBinary: false,
                cautionNote: note
            )
        }

        // npm global package
        if hint == "npm global" || (tool.sourceKind == .npmRegistry && !tool.sourceParam.isEmpty) {
            let pkg = !tool.sourceParam.isEmpty ? tool.sourceParam : tool.name
            return UninstallPlan(
                command: "npm uninstall -g \(pkg)",
                requiresTerminal: false,
                isBlockedSystemBinary: false,
                cautionNote: nil
            )
        }

        // PyPI package (non-Homebrew)
        if tool.sourceKind == .pypi, !tool.sourceParam.isEmpty {
            return UninstallPlan(
                command: "python3 -m pip uninstall -y \(tool.sourceParam)",
                requiresTerminal: false,
                isBlockedSystemBinary: false,
                cautionNote: nil
            )
        }

        // Cargo / Rustup
        if hint == "Cargo / Rustup" {
            if lowerName.contains("rust") {
                return UninstallPlan(
                    command: "rustup self uninstall",
                    requiresTerminal: true,
                    isBlockedSystemBinary: false,
                    cautionNote: "rustup self uninstall asks for interactive confirmation and will open in Terminal."
                )
            }
            return UninstallPlan(
                command: "cargo uninstall \(tool.name.lowercased())",
                requiresTerminal: false,
                isBlockedSystemBinary: false,
                cautionNote: nil
            )
        }

        // Bun / Deno standalone installs
        if hint == "Bun" {
            return UninstallPlan(
                command: "rm -rf ~/.bun",
                requiresTerminal: false,
                isBlockedSystemBinary: false,
                cautionNote: "Removes ~/.bun including globally installed Bun packages."
            )
        }
        if hint == "Deno" {
            return UninstallPlan(
                command: "rm -rf ~/.deno",
                requiresTerminal: false,
                isBlockedSystemBinary: false,
                cautionNote: "Removes ~/.deno including cached Deno binaries."
            )
        }

        // /usr/local/bin manual/pkg binary (typically owned by root -> requires sudo in Terminal)
        if let binaryPath, binaryPath.hasPrefix("/usr/local/") {
            return UninstallPlan(
                command: "sudo rm -f \(ShellExecutor.shared.shellQuoted(binaryPath))",
                requiresTerminal: true,
                isBlockedSystemBinary: false,
                cautionNote: "Installed under /usr/local, which typically requires administrator privileges. Runs in Terminal so macOS handles sudo safely."
            )
        }

        // Homebrew fallback if formula matches
        if tool.sourceKind == .homebrewFormula, !tool.sourceParam.isEmpty {
            return UninstallPlan(
                command: "brew uninstall \(tool.sourceParam)",
                requiresTerminal: false,
                isBlockedSystemBinary: false,
                cautionNote: nil
            )
        }

        return UninstallPlan(
            command: "",
            requiresTerminal: false,
            isBlockedSystemBinary: false,
            cautionNote: "No automatic uninstall command detected for this install location. You can enter a custom command below or remove it from VersionRadar's list."
        )
    }

    private static func majorMinor(_ version: String) -> String {
        let parts = SemVer.normalize(version).split(separator: ".")
        if parts.count >= 2 { return "\(parts[0]).\(parts[1])" }
        return version
    }

    private static func homebrewFormulaName(from binaryPath: String?) -> String? {
        guard let binaryPath, !binaryPath.isEmpty else { return nil }
        let resolved = URL(fileURLWithPath: binaryPath).resolvingSymlinksInPath().path
        let components = resolved.split(separator: "/").map(String.init)
        if let cellarIndex = components.firstIndex(of: "Cellar"), cellarIndex + 1 < components.count {
            return components[cellarIndex + 1]
        }
        return nil
    }
}
