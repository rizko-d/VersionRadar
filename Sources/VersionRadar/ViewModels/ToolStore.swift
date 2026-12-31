import AppKit
import Foundation
import Observation

@Observable
@MainActor
final class ToolStore {
    var tools: [ToolItem] = []
    var states: [UUID: ToolRuntimeState] = [:]
    var isCheckingAll: Bool = false
    var isUpdatingAll: Bool = false
    /// Set by the menu bar popover to ask the dashboard window to open the auto-detect sheet.
    var pendingAutoDetect: Bool = false
    /// Set by the menu bar popover to ask the dashboard window to open the uninstall confirmation sheet.
    var pendingUninstallTool: ToolItem? = nil
    /// Number of tools added silently by first-launch detection (shown once in the popover).
    var firstRunDetectedCount: Int = 0
    var lastGlobalCheck: Date?

    var checkIntervalMinutes: Int {
        didSet {
            UserDefaults.standard.set(checkIntervalMinutes, forKey: Self.intervalKey)
            rescheduleTimer()
        }
    }

    var notificationsEnabled: Bool {
        didSet {
            UserDefaults.standard.set(notificationsEnabled, forKey: Self.notifyKey)
            if notificationsEnabled {
                NotificationManager.shared.requestPermissionIfNeeded()
            }
        }
    }

    var securityChecksEnabled: Bool {
        didSet {
            UserDefaults.standard.set(securityChecksEnabled, forKey: Self.securityKey)
        }
    }

    var preferredTerminal: PreferredTerminal {
        didSet {
            UserDefaults.standard.set(preferredTerminal.rawValue, forKey: Self.terminalKey)
        }
    }

    private var timerTask: Task<Void, Never>?
    private var previousNotifiedVersions: [UUID: String] = [:]

    private static let intervalKey = "VersionRadar.checkIntervalMinutes"
    private static let notifyKey = "VersionRadar.notificationsEnabled"
    private static let securityKey = "VersionRadar.securityChecksEnabled"
    private static let terminalKey = "VersionRadar.preferredTerminal"

    private var storageURL: URL {
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        let dir = appSupport.appendingPathComponent("VersionRadar", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent("tools.json")
    }

    init() {
        let savedInterval = UserDefaults.standard.object(forKey: Self.intervalKey) as? Int
        self.checkIntervalMinutes = savedInterval ?? 360

        if UserDefaults.standard.object(forKey: Self.notifyKey) == nil {
            self.notificationsEnabled = true
        } else {
            self.notificationsEnabled = UserDefaults.standard.bool(forKey: Self.notifyKey)
        }

        if UserDefaults.standard.object(forKey: Self.securityKey) == nil {
            self.securityChecksEnabled = true
        } else {
            self.securityChecksEnabled = UserDefaults.standard.bool(forKey: Self.securityKey)
        }

        if let rawTerminal = UserDefaults.standard.string(forKey: Self.terminalKey),
           let parsed = PreferredTerminal(rawValue: rawTerminal) {
            self.preferredTerminal = parsed
        } else {
            self.preferredTerminal = PreferredTerminal.isITermInstalled ? .iterm : .terminal
        }

        loadTools()
        if notificationsEnabled {
            NotificationManager.shared.requestPermissionIfNeeded()
        }
        rescheduleTimer()
    }

    var updateAvailableCount: Int {
        tools.filter { $0.isEnabled && states[$0.id]?.status == .updateAvailable }.count
    }

    var enabledTools: [ToolItem] {
        tools.filter(\.isEnabled)
    }

    var upToDateCount: Int {
        tools.filter { $0.isEnabled && (states[$0.id]?.status == .upToDate || states[$0.id]?.status == .skipped) }.count
    }

    var skippedCount: Int {
        tools.filter { $0.isEnabled && states[$0.id]?.status == .skipped }.count
    }

    var securityAlertCount: Int {
        tools.filter { $0.isEnabled && (states[$0.id]?.hasSecurityAlert == true) }.count
    }

    var totalCVECount: Int {
        tools.filter(\.isEnabled).reduce(0) { $0 + (states[$1.id]?.security.totalAdvisoryCount ?? 0) }
    }

    /// Runs available updates one at a time (package managers like brew hold locks).
    func updateAll() async {
        guard !isUpdatingAll else { return }
        isUpdatingAll = true
        defer { isUpdatingAll = false }

        let targets = tools.filter { tool in
            let st = state(for: tool)
            return tool.isEnabled && st.status == .updateAvailable && !st.suggestedUpdateCommand.isEmpty && !st.isUpdating
        }
        for tool in targets {
            await runUpdate(for: tool)
        }
    }

    func sortedTools(from list: [ToolItem]) -> [ToolItem] {
        list.sorted { a, b in
            let sa = states[a.id]?.displaySortOrder ?? 5
            let sb = states[b.id]?.displaySortOrder ?? 5
            if sa != sb { return sa < sb }
            return a.name.localizedCaseInsensitiveCompare(b.name) == .orderedAscending
        }
    }

    func state(for tool: ToolItem) -> ToolRuntimeState {
        states[tool.id] ?? ToolRuntimeState()
    }

    func loadTools() {
        if let data = try? Data(contentsOf: storageURL),
           let decoded = try? JSONDecoder().decode([ToolItem].self, from: data),
           !decoded.isEmpty {
            self.tools = decoded
        } else {
            self.tools = PresetCatalog.defaultTools
            saveTools()
        }
    }

    func saveTools() {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        if let data = try? encoder.encode(tools) {
            try? data.write(to: storageURL, options: .atomic)
        }
    }

    func addTool(_ tool: ToolItem) {
        addTools([tool])
    }

    func addTools(_ items: [ToolItem]) {
        guard !items.isEmpty else { return }
        var added: [ToolItem] = []
        for var item in items {
            if tools.contains(where: { $0.id == item.id }) {
                item.id = UUID()
            }
            tools.append(item)
            added.append(item)
        }
        saveTools()
        Task {
            await withTaskGroup(of: Void.self) { group in
                for tool in added {
                    group.addTask { await self.checkTool(tool) }
                }
            }
        }
    }

    /// On the very first launch, silently add every recognised tool found on this Mac.
    func runFirstLaunchDetectionIfNeeded() async {
        let key = "VersionRadar.didFirstAutoDetect"
        guard !UserDefaults.standard.bool(forKey: key) else { return }
        UserDefaults.standard.set(true, forKey: key)

        let found = await ToolDetector.shared.detect(existing: tools)
        let popular = found.filter { $0.group == .popular }.map(\.tool)
        addTools(popular)
        firstRunDetectedCount = popular.count
    }

    func updateTool(_ tool: ToolItem) {
        guard let idx = tools.firstIndex(where: { $0.id == tool.id }) else { return }
        tools[idx] = tool
        saveTools()
        if tool.isEnabled {
            Task {
                await checkTool(tool)
            }
        }
    }

    func deleteTool(_ tool: ToolItem) {
        tools.removeAll { $0.id == tool.id }
        states.removeValue(forKey: tool.id)
        saveTools()
    }

    func resetToDefaults() {
        tools = PresetCatalog.defaultTools
        states = [:]
        saveTools()
        Task {
            await checkAll(notifyIfFound: false)
        }
    }

    func checkAll(notifyIfFound: Bool = false) async {
        guard !isCheckingAll else { return }
        isCheckingAll = true
        defer {
            isCheckingAll = false
            lastGlobalCheck = Date()
        }

        let targets = tools.filter(\.isEnabled)
        await withTaskGroup(of: Void.self) { group in
            for tool in targets {
                group.addTask {
                    await self.checkTool(tool)
                }
            }
        }

        if notifyIfFound && notificationsEnabled {
            var newlyFound: [String] = []
            for tool in targets {
                let st = state(for: tool)
                if st.status == .updateAvailable, let latest = st.latestVersion {
                    if previousNotifiedVersions[tool.id] != latest {
                        previousNotifiedVersions[tool.id] = latest
                        newlyFound.append("\(tool.name) (\(latest))")
                    }
                }
            }
            if !newlyFound.isEmpty {
                NotificationManager.shared.notifyUpdatesAvailable(toolNames: newlyFound)
            }
        }
    }

    func checkTool(_ tool: ToolItem, clearLastActionStatus: Bool = true) async {
        var current = states[tool.id] ?? ToolRuntimeState()
        current.status = .checking
        if clearLastActionStatus {
            current.lastUpdateSucceeded = nil
            current.lastErrorSummary = nil
        }
        states[tool.id] = current

        async let localExecTask = ShellExecutor.shared.run(
            tool.localCommand,
            timeout: 10,
            extraEnv: ["HOMEBREW_NO_AUTO_UPDATE": "1"]
        )
        async let binaryInfoTask = ShellExecutor.shared.resolveExecutableInfo(forLocalCommand: tool.localCommand)
        async let latestResultTask: Result<String, Error> = {
            do {
                let ver = try await VersionFetcher.shared.fetchLatestVersion(for: tool)
                return .success(ver)
            } catch {
                return .failure(error)
            }
        }()

        let localExec = await localExecTask
        let binaryInfo = await binaryInfoTask
        let latestResult = await latestResultTask

        let installedVersion: String? = {
            guard localExec.exitCode == 0 else { return nil }
            return SemVer.extractVersion(from: localExec.combinedOutput, customPattern: tool.localVersionRegex)
        }()

        let latestVersionValue: String? = {
            if case .success(let ver) = latestResult { return ver }
            return nil
        }()

        let suggestedCmd = PresetCatalog.resolveSmartUpdateCommand(
            for: tool,
            installHint: binaryInfo.hint,
            binaryPath: binaryInfo.path,
            installedVersion: installedVersion,
            latestVersion: latestVersionValue
        )
        let uninstallPlan = PresetCatalog.resolveUninstallPlan(
            for: tool,
            installHint: binaryInfo.hint,
            binaryPath: binaryInfo.path
        )

        var next = states[tool.id] ?? ToolRuntimeState()
        next.installedVersion = installedVersion
        next.binaryPath = binaryInfo.path
        next.installSourceHint = binaryInfo.hint
        next.suggestedUpdateCommand = suggestedCmd
        next.uninstallPlan = uninstallPlan
        next.lastCheckedAt = Date()

        switch latestResult {
        case .success(let latest):
            next.latestVersion = latest
            if let installed = installedVersion {
                if SemVer.compare(installed, latest) == .orderedAscending {
                    if isVersionMuted(for: tool, installed: installed, latest: latest) {
                        next.status = .skipped
                    } else {
                        next.status = .updateAvailable
                    }
                } else {
                    next.status = .upToDate
                }
            } else {
                next.status = .notInstalled
            }
        case .failure(let error):
            if installedVersion == nil && binaryInfo.path == nil {
                next.status = .notInstalled
            } else {
                next.status = .error(error.localizedDescription)
            }
        }

        if securityChecksEnabled, let installedVersion {
            next.security = await SecurityScanner.shared.scan(tool: tool, installedVersion: installedVersion)
        } else {
            next.security = SecurityScanResult()
        }

        next.displaySortOrder = next.hasSecurityAlert ? -1 : next.status.sortOrder
        states[tool.id] = next
    }

    func runUpdate(for tool: ToolItem, customCommand: String? = nil) async {
        let current = state(for: tool)
        let command = (customCommand ?? current.suggestedUpdateCommand).trimmingCharacters(in: .whitespacesAndNewlines)
        guard !command.isEmpty else { return }

        let beforeVersion = current.installedVersion

        var updatingState = current
        updatingState.isUpdating = true
        updatingState.lastUpdateSucceeded = nil
        updatingState.lastErrorSummary = nil
        updatingState.updateLog = "$ \(command)\n"
        states[tool.id] = updatingState

        let result = await ShellExecutor.shared.run(command, timeout: 300) { chunk in
            Task { @MainActor in
                var st = self.states[tool.id] ?? ToolRuntimeState()
                st.updateLog += chunk
                self.states[tool.id] = st
            }
        }

        var finishedState = states[tool.id] ?? ToolRuntimeState()
        finishedState.isUpdating = false
        finishedState.lastUpdateSucceeded = (result.exitCode == 0)
        if result.exitCode != 0 {
            finishedState.lastErrorSummary = Self.extractFailureReason(from: result)
            finishedState.updateLog += "\n[Exit code: \(result.exitCode)]"
        } else {
            finishedState.lastErrorSummary = nil
            finishedState.updateLog += "\n[Completed successfully]"
        }
        states[tool.id] = finishedState

        ShellExecutor.shared.refreshPATH()
        await checkTool(tool, clearLastActionStatus: false)

        if result.exitCode == 0,
           let before = beforeVersion,
           var afterState = states[tool.id],
           afterState.status == .updateAvailable,
           afterState.installedVersion == before {
            let pathNote = afterState.binaryPath.map { " (\($0))" } ?? ""
            afterState.updateLog += "\n⚠️ Active version is still \(before)\(pathNote). Another installation earlier in PATH may be shadowing it (check with: which -a \(ToolDetector.binaryName(of: tool.localCommand) ?? tool.name.lowercased()))."
            states[tool.id] = afterState
        }
    }

    func runUninstall(for tool: ToolItem, command: String, removeFromListOnSuccess: Bool) async {
        let trimmed = command.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }

        var working = state(for: tool)
        working.isUpdating = true
        working.lastUpdateSucceeded = nil
        working.lastErrorSummary = nil
        working.updateLog = "$ \(trimmed)\n"
        states[tool.id] = working

        let result = await ShellExecutor.shared.run(trimmed, timeout: 300) { chunk in
            Task { @MainActor in
                var st = self.states[tool.id] ?? ToolRuntimeState()
                st.updateLog += chunk
                self.states[tool.id] = st
            }
        }

        var finished = states[tool.id] ?? ToolRuntimeState()
        finished.isUpdating = false
        finished.lastUpdateSucceeded = (result.exitCode == 0)
        if result.exitCode != 0 {
            finished.lastErrorSummary = Self.extractFailureReason(from: result)
            finished.updateLog += "\n[Exit code: \(result.exitCode)]"
        } else {
            finished.lastErrorSummary = nil
            finished.updateLog += "\n[Uninstalled successfully]"
        }
        states[tool.id] = finished

        ShellExecutor.shared.refreshPATH()
        if result.exitCode == 0 && removeFromListOnSuccess {
            deleteTool(tool)
        } else {
            await checkTool(tool, clearLastActionStatus: false)
        }
    }

    func isVersionMuted(for tool: ToolItem, installed: String, latest: String) -> Bool {
        if let skipped = tool.skippedVersion, !skipped.isEmpty,
           SemVer.compare(latest, skipped) != .orderedDescending {
            return true
        }
        if tool.ignoreMajorUpdates && SemVer.isMajorUpgrade(from: installed, to: latest) {
            return true
        }
        return false
    }

    func skipVersion(_ version: String, for tool: ToolItem) {
        guard let idx = tools.firstIndex(where: { $0.id == tool.id }) else { return }
        tools[idx].skippedVersion = SemVer.normalize(version)
        saveTools()
        recomputeMutedStatus(for: tools[idx])
    }

    func clearSkippedVersion(for tool: ToolItem) {
        guard let idx = tools.firstIndex(where: { $0.id == tool.id }) else { return }
        tools[idx].skippedVersion = nil
        saveTools()
        recomputeMutedStatus(for: tools[idx])
    }

    func setIgnoreMajorUpdates(_ ignore: Bool, for tool: ToolItem) {
        guard let idx = tools.firstIndex(where: { $0.id == tool.id }) else { return }
        tools[idx].ignoreMajorUpdates = ignore
        saveTools()
        recomputeMutedStatus(for: tools[idx])
    }

    private func recomputeMutedStatus(for tool: ToolItem) {
        guard var st = states[tool.id],
              let installed = st.installedVersion,
              let latest = st.latestVersion else { return }
        if SemVer.compare(installed, latest) == .orderedAscending {
            st.status = isVersionMuted(for: tool, installed: installed, latest: latest) ? .skipped : .updateAvailable
        } else {
            st.status = .upToDate
        }
        st.displaySortOrder = st.hasSecurityAlert ? -1 : st.status.sortOrder
        states[tool.id] = st
    }

    func loadReleaseNotes(for tool: ToolItem, force: Bool = false) async {
        var st = state(for: tool)
        if !force && (st.releaseNotes != nil || st.isLoadingReleaseNotes) { return }
        st.isLoadingReleaseNotes = true
        st.releaseNotesError = nil
        states[tool.id] = st

        let targetVersion = st.latestVersion ?? st.installedVersion
        let result = await ReleaseNotesService.shared.fetchLatestNotes(for: tool, targetVersion: targetVersion)
        var updated = states[tool.id] ?? ToolRuntimeState()
        updated.isLoadingReleaseNotes = false
        switch result {
        case .success(let entry):
            updated.releaseNotes = entry
            updated.releaseNotesError = nil
        case .failure(let error):
            updated.releaseNotesError = error.localizedDescription
        }
        states[tool.id] = updated
    }

    func openInTerminal(_ command: String) {
        let escaped = command
            .replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "\"", with: "\\\"")
        let useITerm = (preferredTerminal == .iterm && PreferredTerminal.isITermInstalled)
        let script: String
        if useITerm {
            script = """
            tell application "iTerm"
                activate
                create window with default profile command "\(escaped)"
            end tell
            """
        } else {
            script = """
            tell application "Terminal"
                activate
                do script "\(escaped)"
            end tell
            """
        }
        Task.detached {
            let process = Process()
            process.executableURL = URL(fileURLWithPath: "/usr/bin/osascript")
            process.arguments = ["-e", script]
            try? process.run()
        }
    }

    func copyToClipboard(_ text: String) {
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(text, forType: .string)
    }

    private static func extractFailureReason(from result: ShellResult) -> String {
        if result.exitCode == -1 {
            return "Command timed out or failed to launch."
        }

        let priorityPatterns = [
            "Error:", "error:", "ERROR:", "fatal:", "npm error",
            "Permission denied", "command not found", "Cannot uninstall",
            "not installed", "EACCES", "EPERM", "No such file",
            "externally-managed-environment", "Could not resolve host",
            "Failed to", "failed:"
        ]

        let rawLines = (result.stderr + "\n" + result.stdout)
            .split(whereSeparator: \.isNewline)
            .map { line -> String in
                var s = String(line).trimmingCharacters(in: .whitespacesAndNewlines)
                for prefix in ["× ", "╰─> ", "└─ ", "==> "] {
                    if s.hasPrefix(prefix) { s.removeFirst(prefix.count) }
                }
                return s.trimmingCharacters(in: .whitespaces)
            }
            .filter { !$0.isEmpty && !$0.hasPrefix("[Exit code:") && !$0.hasPrefix("hint:") }

        if let match = rawLines.last(where: { line in
            priorityPatterns.contains(where: { line.localizedCaseInsensitiveContains($0) })
        }) {
            return String(match.prefix(180))
        }

        if let lastLine = rawLines.last {
            return String(lastLine.prefix(180))
        }

        return "Command failed with exit code \(result.exitCode)."
    }

    private func rescheduleTimer() {
        timerTask?.cancel()
        guard checkIntervalMinutes > 0 else { return }
        let intervalSeconds = UInt64(checkIntervalMinutes) * 60
        timerTask = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: intervalSeconds * 1_000_000_000)
                guard !Task.isCancelled, let self else { break }
                await self.checkAll(notifyIfFound: true)
            }
        }
    }
}
