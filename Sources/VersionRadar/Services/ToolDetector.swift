import Foundation

enum DetectGroup: Int, CaseIterable, Identifiable, Sendable {
    case popular
    case npmGlobal
    case brewFormula
    case brewCask

    var id: Int { rawValue }

    var title: String {
        switch self {
        case .popular: return "Popular Tools"
        case .npmGlobal: return "Global npm Packages"
        case .brewFormula: return "Homebrew Formulae"
        case .brewCask: return "Homebrew Casks (Apps)"
        }
    }

    var subtitle: String {
        switch self {
        case .popular: return "Recognized runtimes & CLIs found in your PATH"
        case .npmGlobal: return "Installed globally via npm install -g"
        case .brewFormula: return "Top-level formulae you installed directly (excluding dependencies)"
        case .brewCask: return "macOS apps installed via brew install --cask"
        }
    }

    var symbol: String {
        switch self {
        case .popular: return "star.fill"
        case .npmGlobal: return "shippingbox.fill"
        case .brewFormula: return "mug.fill"
        case .brewCask: return "macwindow"
        }
    }

    /// Groups that are pre-checked in the review sheet.
    var defaultSelected: Bool {
        switch self {
        case .popular, .npmGlobal: return true
        case .brewFormula, .brewCask: return false
        }
    }
}

struct DetectedTool: Identifiable, Hashable, Sendable {
    let id: String
    let tool: ToolItem
    let group: DetectGroup
    let version: String?
    let location: String?
}

/// Scans the Mac for installed developer tools that are not yet tracked.
final class ToolDetector: @unchecked Sendable {
    static let shared = ToolDetector()

    private let shell = ShellExecutor.shared
    private let brewEnv = ["HOMEBREW_NO_AUTO_UPDATE": "1", "HOMEBREW_NO_ENV_HINTS": "1"]
    private static let versionDirRegex = #"^([^\s_,]+)"#

    private init() {}

    func detect(existing: [ToolItem]) async -> [DetectedTool] {
        async let popularTask = detectPresets()
        async let npmTask = detectNpmGlobals()
        async let brewTask = detectBrew()

        let popular = await popularTask
        let npm = await npmTask
        let brew = await brewTask

        // Names/sources already covered by presets, so brew/npm scans don't duplicate them.
        let presets = PresetCatalog.allPresets
        var coveredNpm: Set<String> = ["npm", "corepack"]
        var coveredBrew: Set<String> = ["node", "python", "brew"]
        for preset in presets {
            let param = preset.sourceParam.lowercased()
            switch preset.sourceKind {
            case .npmRegistry: coveredNpm.insert(param)
            case .homebrewFormula, .homebrewCask: coveredBrew.insert(param)
            default: break
            }
            if let bin = Self.binaryName(of: preset.localCommand) {
                coveredBrew.insert(bin.lowercased())
            }
        }

        let filteredNpm = npm.filter { !coveredNpm.contains($0.tool.sourceParam.lowercased()) }
        let filteredBrew = brew.filter { item in
            let name = item.tool.sourceParam.lowercased()
            if item.group == .brewFormula {
                if coveredBrew.contains(name) { return false }
                if name.hasPrefix("python@") || name.hasPrefix("node@") { return false }
            }
            return true
        }

        // Exclude anything the user already tracks.
        let existingNames = Set(existing.map { $0.name.lowercased() })
        let existingSources = Set(existing.map { Self.sourceKey($0) })

        return (popular + filteredNpm + filteredBrew).filter { item in
            !existingNames.contains(item.tool.name.lowercased()) &&
            !existingSources.contains(Self.sourceKey(item.tool))
        }
    }

    // MARK: - Presets on PATH

    private func detectPresets() async -> [DetectedTool] {
        // Node.js (Current) duplicates the LTS preset for the same binary.
        let presets = PresetCatalog.allPresets.filter { $0.name != "Node.js (Current)" }

        let found = await withTaskGroup(of: DetectedTool?.self) { group -> [DetectedTool] in
            for preset in presets {
                group.addTask {
                    let info = await self.shell.resolveExecutableInfo(forLocalCommand: preset.localCommand)
                    guard let path = info.path else { return nil }

                    let res = await self.shell.run(preset.localCommand, timeout: 8, extraEnv: self.brewEnv)
                    guard res.exitCode == 0,
                          let version = SemVer.extractVersion(from: res.combinedOutput, customPattern: preset.localVersionRegex) else {
                        return nil
                    }

                    var tool = preset
                    tool.id = UUID()
                    return DetectedTool(
                        id: "popular:\(preset.name)",
                        tool: tool,
                        group: .popular,
                        version: version,
                        location: info.hint.map { "\($0) · \(path)" } ?? path
                    )
                }
            }
            var results: [DetectedTool] = []
            for await item in group {
                if let item { results.append(item) }
            }
            return results
        }

        let order = Dictionary(uniqueKeysWithValues: presets.enumerated().map { ($1.name, $0) })
        return found.sorted { (order[$0.tool.name] ?? 0) < (order[$1.tool.name] ?? 0) }
    }

    // MARK: - npm globals

    private func detectNpmGlobals() async -> [DetectedTool] {
        let rootRes = await shell.run("npm root -g", timeout: 10)
        let root = rootRes.stdout.trimmingCharacters(in: .whitespacesAndNewlines)
        guard rootRes.exitCode == 0, !root.isEmpty else { return [] }

        let lsRes = await shell.run("npm ls -g --depth=0 --json", timeout: 20)
        guard let data = lsRes.stdout.data(using: .utf8),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let deps = json["dependencies"] as? [String: Any] else {
            return []
        }

        return deps.keys.sorted().compactMap { name -> DetectedTool? in
            let info = deps[name] as? [String: Any]
            let version = (info?["version"] as? String).map(SemVer.normalize)
            let pkgJSON = "\(root)/\(name)/package.json"

            let tool = ToolItem(
                name: name,
                symbolName: "shippingbox",
                category: "npm Global",
                localCommand: "cat \(shell.shellQuoted(pkgJSON))",
                localVersionRegex: #""version"\s*:\s*"([^"]+)""#,
                sourceKind: .npmRegistry,
                sourceParam: name,
                updateCommand: "npm install -g \(name)@latest",
                releaseNotesURL: "https://www.npmjs.com/package/\(name)"
            )
            return DetectedTool(
                id: "npm:\(name)",
                tool: tool,
                group: .npmGlobal,
                version: version,
                location: "npm global · \(root)/\(name)"
            )
        }
    }

    // MARK: - Homebrew

    private func detectBrew() async -> [DetectedTool] {
        let prefixRes = await shell.run("brew --prefix", timeout: 10, extraEnv: brewEnv)
        let prefix = prefixRes.stdout.trimmingCharacters(in: .whitespacesAndNewlines)
        guard prefixRes.exitCode == 0, !prefix.isEmpty else { return [] }

        let cellar = "\(prefix)/Cellar"
        let caskroom = "\(prefix)/Caskroom"

        async let leavesTask = shell.run("brew leaves", timeout: 30, extraEnv: brewEnv)
        async let casksTask = shell.run("brew list --cask -1", timeout: 30, extraEnv: brewEnv)
        let leaves = await leavesTask
        let casks = await casksTask

        var results: [DetectedTool] = []

        for name in Self.lines(leaves.stdout) where !name.contains("/") {
            let dir = "\(cellar)/\(name)"
            guard let version = latestVersionDir(in: dir) else { continue }
            let tool = ToolItem(
                name: name,
                symbolName: "mug",
                category: "Homebrew",
                localCommand: "ls -1 \(shell.shellQuoted(dir)) | tail -1",
                localVersionRegex: Self.versionDirRegex,
                sourceKind: .homebrewFormula,
                sourceParam: name,
                updateCommand: "brew upgrade \(name)",
                releaseNotesURL: "https://formulae.brew.sh/formula/\(name)"
            )
            results.append(DetectedTool(
                id: "brew:\(name)",
                tool: tool,
                group: .brewFormula,
                version: version,
                location: "Homebrew · \(dir)"
            ))
        }

        for token in Self.lines(casks.stdout) where !token.contains("/") {
            let dir = "\(caskroom)/\(token)"
            guard let version = latestVersionDir(in: dir), version.lowercased() != "latest" else { continue }
            let tool = ToolItem(
                name: token,
                symbolName: "macwindow",
                category: "Homebrew Cask",
                localCommand: "ls -1 \(shell.shellQuoted(dir)) | grep -v '^\\.' | tail -1",
                localVersionRegex: Self.versionDirRegex,
                sourceKind: .homebrewCask,
                sourceParam: token,
                updateCommand: "brew upgrade --cask \(token)",
                releaseNotesURL: "https://formulae.brew.sh/cask/\(token)"
            )
            results.append(DetectedTool(
                id: "cask:\(token)",
                tool: tool,
                group: .brewCask,
                version: version,
                location: "Homebrew Cask · \(dir)"
            ))
        }

        return results
    }

    private func latestVersionDir(in path: String) -> String? {
        guard let entries = try? FileManager.default.contentsOfDirectory(atPath: path) else { return nil }
        let versions = entries
            .filter { !$0.hasPrefix(".") }
            .compactMap { SemVer.extractVersion(from: $0, customPattern: Self.versionDirRegex) }
        return versions.max { SemVer.compare($0, $1) == .orderedAscending }
    }

    // MARK: - Helpers

    private static func lines(_ text: String) -> [String] {
        text.split(whereSeparator: \.isNewline)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
    }

    private static func sourceKey(_ tool: ToolItem) -> String {
        "\(tool.sourceKind.rawValue):\(tool.sourceParam.lowercased())"
    }

    static func binaryName(of command: String) -> String? {
        command.split(whereSeparator: { $0.isWhitespace })
            .map(String.init)
            .first { !$0.contains("=") }
    }
}
