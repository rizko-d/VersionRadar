import Foundation

enum VersionSourceKind: String, Codable, CaseIterable, Identifiable, Hashable {
    case nodeLTS
    case nodeCurrent
    case npmRegistry
    case pypi
    case pythonOfficial
    case homebrewFormula
    case homebrewCask
    case githubRelease
    case jsonKeyPath
    case shellCommand

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .nodeLTS: return "Node.js Official (LTS)"
        case .nodeCurrent: return "Node.js Official (Current)"
        case .npmRegistry: return "npm Registry"
        case .pypi: return "PyPI Package"
        case .pythonOfficial: return "Python Official (endoflife.date)"
        case .homebrewFormula: return "Homebrew Formula"
        case .homebrewCask: return "Homebrew Cask"
        case .githubRelease: return "GitHub Latest Release"
        case .jsonKeyPath: return "Custom JSON API"
        case .shellCommand: return "Shell Command"
        }
    }

    var paramLabel: String {
        switch self {
        case .nodeLTS, .nodeCurrent, .pythonOfficial:
            return "Parameter (optional)"
        case .npmRegistry:
            return "npm package name (e.g. npm, pnpm, typescript)"
        case .pypi:
            return "PyPI package name (e.g. pip, uv)"
        case .homebrewFormula:
            return "Formula name (e.g. git, go, bun, deno)"
        case .homebrewCask:
            return "Cask token (e.g. docker, visual-studio-code)"
        case .githubRelease:
            return "GitHub repo (owner/repo)"
        case .jsonKeyPath:
            return "JSON Endpoint URL"
        case .shellCommand:
            return "Shell command printing latest version"
        }
    }

    var requiresParam: Bool {
        switch self {
        case .nodeLTS, .nodeCurrent, .pythonOfficial:
            return false
        default:
            return true
        }
    }

    var supportsSecondaryParam: Bool {
        self == .jsonKeyPath
    }
}

struct ToolItem: Identifiable, Codable, Equatable, Hashable {
    var id: UUID
    var name: String
    var symbolName: String
    var category: String
    var localCommand: String
    var localVersionRegex: String
    var sourceKind: VersionSourceKind
    var sourceParam: String
    var sourceSecondaryParam: String
    var updateCommand: String
    var uninstallCommand: String
    var releaseNotesURL: String
    var isEnabled: Bool
    var skippedVersion: String?
    var ignoreMajorUpdates: Bool

    init(
        id: UUID = UUID(),
        name: String,
        symbolName: String = "terminal.fill",
        category: String = "Tool",
        localCommand: String,
        localVersionRegex: String = "",
        sourceKind: VersionSourceKind,
        sourceParam: String = "",
        sourceSecondaryParam: String = "",
        updateCommand: String = "",
        uninstallCommand: String = "",
        releaseNotesURL: String = "",
        isEnabled: Bool = true,
        skippedVersion: String? = nil,
        ignoreMajorUpdates: Bool = false
    ) {
        self.id = id
        self.name = name
        self.symbolName = symbolName
        self.category = category
        self.localCommand = localCommand
        self.localVersionRegex = localVersionRegex
        self.sourceKind = sourceKind
        self.sourceParam = sourceParam
        self.sourceSecondaryParam = sourceSecondaryParam
        self.updateCommand = updateCommand
        self.uninstallCommand = uninstallCommand
        self.releaseNotesURL = releaseNotesURL
        self.isEnabled = isEnabled
        self.skippedVersion = skippedVersion
        self.ignoreMajorUpdates = ignoreMajorUpdates
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(UUID.self, forKey: .id)
        name = try c.decode(String.self, forKey: .name)
        symbolName = try c.decodeIfPresent(String.self, forKey: .symbolName) ?? "terminal.fill"
        category = try c.decodeIfPresent(String.self, forKey: .category) ?? "Tool"
        localCommand = try c.decode(String.self, forKey: .localCommand)
        localVersionRegex = try c.decodeIfPresent(String.self, forKey: .localVersionRegex) ?? ""
        sourceKind = try c.decode(VersionSourceKind.self, forKey: .sourceKind)
        sourceParam = try c.decodeIfPresent(String.self, forKey: .sourceParam) ?? ""
        sourceSecondaryParam = try c.decodeIfPresent(String.self, forKey: .sourceSecondaryParam) ?? ""
        updateCommand = try c.decodeIfPresent(String.self, forKey: .updateCommand) ?? ""
        uninstallCommand = try c.decodeIfPresent(String.self, forKey: .uninstallCommand) ?? ""
        releaseNotesURL = try c.decodeIfPresent(String.self, forKey: .releaseNotesURL) ?? ""
        isEnabled = try c.decodeIfPresent(Bool.self, forKey: .isEnabled) ?? true
        skippedVersion = try c.decodeIfPresent(String.self, forKey: .skippedVersion)
        ignoreMajorUpdates = try c.decodeIfPresent(Bool.self, forKey: .ignoreMajorUpdates) ?? false
    }
}

enum PreferredTerminal: String, Codable, CaseIterable, Identifiable, Sendable {
    case terminal
    case iterm

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .terminal: return "Terminal.app"
        case .iterm: return "iTerm2"
        }
    }

    static var isITermInstalled: Bool {
        FileManager.default.fileExists(atPath: "/Applications/iTerm.app") ||
        FileManager.default.fileExists(atPath: "\(NSHomeDirectory())/Applications/iTerm.app")
    }
}

struct ReleaseNotesEntry: Equatable, Sendable {
    let title: String
    let tagName: String
    let publishedAt: Date?
    let body: String
    let htmlURL: String
}

enum ToolCheckStatus: Equatable {
    case idle
    case checking
    case upToDate
    case updateAvailable
    case skipped
    case notInstalled
    case error(String)

    var sortOrder: Int {
        switch self {
        case .updateAvailable: return 0
        case .checking: return 1
        case .error: return 2
        case .skipped: return 3
        case .upToDate: return 4
        case .notInstalled: return 5
        case .idle: return 6
        }
    }
}

struct UninstallPlan: Equatable, Sendable {
    var command: String
    var requiresTerminal: Bool
    var isBlockedSystemBinary: Bool
    var cautionNote: String?

    var canRunInApp: Bool {
        !command.isEmpty && !requiresTerminal && !isBlockedSystemBinary
    }
}

struct ToolRuntimeState: Equatable {
    var status: ToolCheckStatus = .idle
    var installedVersion: String?
    var latestVersion: String?
    var binaryPath: String?
    var installSourceHint: String?
    var suggestedUpdateCommand: String = ""
    var uninstallPlan: UninstallPlan = UninstallPlan(command: "", requiresTerminal: false, isBlockedSystemBinary: false, cautionNote: nil)
    var lastCheckedAt: Date?
    var isUpdating: Bool = false
    var updateLog: String = ""
    var lastUpdateSucceeded: Bool?
    var lastErrorSummary: String? = nil
    var security: SecurityScanResult = SecurityScanResult()
    var releaseNotes: ReleaseNotesEntry? = nil
    var isLoadingReleaseNotes: Bool = false
    var releaseNotesError: String? = nil
    /// Sort key that only changes once a check settles, so rows don't jump while refreshing.
    var displaySortOrder: Int = 6

    var hasSecurityAlert: Bool {
        security.totalAdvisoryCount > 0 || security.isEOL
    }

    var highestSeverity: AdvisorySeverity? {
        security.advisories.first?.severity
    }
}
