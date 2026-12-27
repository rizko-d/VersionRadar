import AppKit
import SwiftUI

struct MainWindowView: View {
    @Bindable var store: ToolStore
    @Binding var pendingEditorMode: ToolEditorSheet.Mode?

    @State private var selectedToolID: UUID?
    @State private var searchText = ""
    @State private var statusFilter: WindowFilter = .all
    @State private var editorMode: ToolEditorSheet.Mode?
    @State private var showSettingsSheet = false
    @State private var showAutoDetect = false
    @State private var uninstallTool: ToolItem?
    @State private var editableCommandDraft = ""
    @State private var copiedFeedback = false

    enum WindowFilter: String, CaseIterable, Identifiable {
        case all = "All"
        case updates = "Updates"
        case upToDate = "Up to Date"
        case missing = "Not Installed"

        var id: String { rawValue }
    }

    var body: some View {
        NavigationSplitView {
            sidebarContent
                .navigationSplitViewColumnWidth(min: 310, ideal: 350, max: 430)
        } detail: {
            detailContent
        }
        .frame(minWidth: 840, minHeight: 540)
        .toolbar {
            ToolbarItemGroup(placement: .primaryAction) {
                Button {
                    showAutoDetect = true
                } label: {
                    Label("Auto-Detect", systemImage: "wand.and.stars")
                }
                .help("Scan tools installed on this Mac")

                Button {
                    Task { await store.checkAll(notifyIfFound: false) }
                } label: {
                    if store.isCheckingAll {
                        ProgressView().controlSize(.small)
                    } else {
                        Label("Check All", systemImage: "arrow.clockwise")
                    }
                }
                .disabled(store.isCheckingAll)

                Button {
                    editorMode = .add
                } label: {
                    Label("Add Tool", systemImage: "plus")
                }

                Button {
                    showSettingsSheet = true
                } label: {
                    Label("Settings", systemImage: "gearshape")
                }
            }
        }
        .sheet(item: $editorMode) { mode in
            ToolEditorSheet(
                mode: mode,
                existingToolNames: Set(store.tools.map { $0.name.lowercased() }),
                onSave: { item in
                    switch mode {
                    case .add:
                        store.addTool(item)
                        selectedToolID = item.id
                    case .edit:
                        store.updateTool(item)
                    }
                },
                onDelete: { item in
                    store.deleteTool(item)
                    if selectedToolID == item.id {
                        selectedToolID = store.tools.first?.id
                    }
                }
            )
        }
        .sheet(isPresented: $showAutoDetect) {
            AutoDetectSheet(store: store)
        }
        .sheet(item: $uninstallTool) { tool in
            UninstallSheet(
                tool: tool,
                state: store.state(for: tool),
                onRunInApp: { cmd, removeAfter in
                    Task {
                        await store.runUninstall(for: tool, command: cmd, removeFromListOnSuccess: removeAfter)
                        if removeAfter && selectedToolID == tool.id {
                            selectedToolID = store.tools.first?.id
                        }
                    }
                },
                onOpenInTerminal: { cmd in
                    store.openInTerminal(cmd)
                },
                onRemoveFromListOnly: {
                    store.deleteTool(tool)
                    if selectedToolID == tool.id {
                        selectedToolID = store.tools.first?.id
                    }
                },
                onCopyCommand: { cmd in
                    store.copyToClipboard(cmd)
                }
            )
        }
        .onAppear {
            consumePendingAutoDetect()
            consumePendingUninstall()
        }
        .onChange(of: store.pendingAutoDetect) { _, _ in
            consumePendingAutoDetect()
        }
        .onChange(of: store.pendingUninstallTool?.id) { _, _ in
            consumePendingUninstall()
        }
        .sheet(isPresented: $showSettingsSheet) {
            settingsSheet
        }
        .onAppear {
            consumePendingEditor()
            if selectedToolID == nil {
                selectedToolID = store.sortedTools(from: store.tools).first?.id
            }
        }
        .onChange(of: pendingEditorMode?.id) { _, _ in
            consumePendingEditor()
        }
        .onChange(of: selectedToolID) { _, newID in
            if let newID, let tool = store.tools.first(where: { $0.id == newID }) {
                editableCommandDraft = store.state(for: tool).suggestedUpdateCommand
            }
        }
    }

    private var sidebarContent: some View {
        VStack(spacing: 0) {
            VStack(spacing: 8) {
                HStack(spacing: 6) {
                    Image(systemName: "magnifyingglass")
                        .foregroundStyle(.secondary)
                    TextField("Search by name or category...", text: $searchText)
                        .textFieldStyle(.plain)
                }
                .padding(7)
                .background(Color(nsColor: .controlBackgroundColor))
                .clipShape(RoundedRectangle(cornerRadius: 8))

                Picker("", selection: $statusFilter) {
                    ForEach(WindowFilter.allCases) { f in
                        Text(f.rawValue).tag(f)
                    }
                }
                .pickerStyle(.segmented)
            }
            .padding(10)

            Divider()

            ScrollView {
                LazyVStack(spacing: 4) {
                    ForEach(filteredTools) { tool in
                        let st = store.state(for: tool)
                        let isSelected = (selectedToolID == tool.id)
                        Button {
                            selectedToolID = tool.id
                        } label: {
                            HStack(spacing: 10) {
                                ToolIconBadge(symbol: tool.symbolName, color: statusColor(st.status), size: 28)

                                VStack(alignment: .leading, spacing: 2) {
                                    HStack(spacing: 6) {
                                        Text(tool.name)
                                            .font(.system(size: 13, weight: .semibold))
                                            .foregroundStyle(.primary)
                                            .opacity(tool.isEnabled ? 1 : 0.5)
                                        if !tool.isEnabled {
                                            Text("Disabled")
                                                .font(.caption2)
                                                .foregroundStyle(.secondary)
                                        }
                                    }

                                    Text(sidebarSubtitle(for: tool, state: st))
                                        .font(.system(size: 11, design: .monospaced))
                                        .foregroundStyle(st.status == .updateAvailable ? Theme.update : Color.secondary)
                                        .lineLimit(1)
                                }

                                Spacer()

                                if st.status == .checking || st.isUpdating {
                                    ProgressView().controlSize(.small)
                                } else if st.hasSecurityAlert {
                                    Image(systemName: "exclamationmark.shield.fill")
                                        .font(.system(size: 12))
                                        .foregroundStyle(Theme.danger)
                                } else if st.status == .updateAvailable {
                                    Circle()
                                        .fill(Theme.update)
                                        .frame(width: 8, height: 8)
                                }
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 8)
                            .background(
                                RoundedRectangle(cornerRadius: 10, style: .continuous)
                                    .fill(isSelected ? Theme.info.opacity(0.18) : Color.clear)
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 10, style: .continuous)
                                    .strokeBorder(isSelected ? Theme.info.opacity(0.4) : Color.clear, lineWidth: 1)
                            )
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(8)
            }
        }
    }

    @ViewBuilder
    private var detailContent: some View {
        if let tool = selectedTool {
            let st = store.state(for: tool)
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    detailHeader(tool: tool, state: st)
                    versionCards(tool: tool, state: st)
                    if st.security.scanned || st.hasSecurityAlert {
                        securityAdvisoriesCard(tool: tool, state: st)
                    }
                    environmentDetails(tool: tool, state: st)
                    updateCommandCard(tool: tool, state: st)

                    if !st.updateLog.isEmpty {
                        updateLogCard(state: st)
                    }
                }
                .padding(22)
            }
            .onAppear {
                editableCommandDraft = st.suggestedUpdateCommand
            }
            .onChange(of: st.suggestedUpdateCommand) { _, newValue in
                if editableCommandDraft.isEmpty {
                    editableCommandDraft = newValue
                }
            }
        } else {
            ContentUnavailableView(
                "Select a Tool",
                systemImage: "arrow.triangle.2.circlepath.circle",
                description: Text("Select a tool on the left to view version details, update commands, and logs.")
            )
        }
    }

    private func detailHeader(tool: ToolItem, state: ToolRuntimeState) -> some View {
        HStack(spacing: 14) {
            ZStack {
                RoundedRectangle(cornerRadius: 12)
                    .fill(statusColor(state.status).opacity(0.15))
                    .frame(width: 48, height: 48)
                Image(systemName: tool.symbolName)
                    .font(.title2)
                    .foregroundStyle(statusColor(state.status))
            }

            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 8) {
                    Text(tool.name)
                        .font(.title2.bold())
                    Text(tool.category)
                        .font(.caption)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 2)
                        .background(Color.secondary.opacity(0.14))
                        .clipShape(Capsule())
                }
                Text(tool.sourceKind.displayName + (tool.sourceParam.isEmpty ? "" : " • \(tool.sourceParam)"))
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }

            Spacer()

            HStack(spacing: 8) {
                Button {
                    Task { await store.checkTool(tool) }
                } label: {
                    Label("Check", systemImage: "arrow.clockwise")
                }
                .disabled(state.status == .checking)

                Button {
                    editorMode = .edit(tool)
                } label: {
                    Label("Edit", systemImage: "pencil")
                }

                if let url = URL(string: tool.releaseNotesURL), !tool.releaseNotesURL.isEmpty {
                    Button {
                        NSWorkspace.shared.open(url)
                    } label: {
                        Label("Release Notes", systemImage: "safari")
                    }
                }

                if state.installedVersion != nil {
                    Button(role: .destructive) {
                        uninstallTool = tool
                    } label: {
                        Label("Uninstall…", systemImage: "trash")
                    }
                    .tint(Theme.danger)
                    .disabled(state.isUpdating)
                    .help(state.uninstallPlan.isBlockedSystemBinary ? "Protected macOS system binary" : "Uninstall \(tool.name) from this Mac")
                }
            }
        }
    }

    private func versionCards(tool: ToolItem, state: ToolRuntimeState) -> some View {
        HStack(spacing: 12) {
            versionCard(
                title: "Installed Version",
                value: state.installedVersion ?? (state.status == .checking ? "Checking..." : "Not found"),
                accent: state.installedVersion == nil ? .secondary : .primary
            )

            versionCard(
                title: "Latest Version",
                value: state.latestVersion ?? (state.status == .checking ? "Checking..." : "-"),
                accent: state.status == .updateAvailable ? Theme.update : Theme.ok
            )

            versionCard(
                title: "Status",
                value: statusLabel(state.status),
                accent: statusColor(state.status)
            )
        }
    }

    private func versionCard(title: String, value: String, accent: Color) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
            Text(value)
                .font(.system(.title3, design: .monospaced, weight: .semibold))
                .foregroundStyle(accent)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(Color(nsColor: .controlBackgroundColor))
        .clipShape(RoundedRectangle(cornerRadius: 10))
    }

    private func securityAdvisoriesCard(tool: ToolItem, state: ToolRuntimeState) -> some View {
        let sec = state.security
        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label("Security Advisories (CVE & EOL)", systemImage: state.hasSecurityAlert ? "exclamationmark.shield.fill" : "checkmark.shield.fill")
                    .font(.headline)
                    .foregroundStyle(state.hasSecurityAlert ? Theme.danger : Theme.ok)
                Spacer()
                if sec.totalAdvisoryCount > 0 {
                    Text("\(sec.totalAdvisoryCount) \(sec.totalAdvisoryCount == 1 ? "CVE" : "CVEs")")
                        .font(.caption.bold())
                        .padding(.horizontal, 8)
                        .padding(.vertical, 2)
                        .background(Capsule().fill(Theme.danger.opacity(0.18)))
                        .foregroundStyle(Theme.danger)
                } else if !sec.isEOL {
                    Text("Clean")
                        .font(.caption.bold())
                        .padding(.horizontal, 8)
                        .padding(.vertical, 2)
                        .background(Capsule().fill(Theme.ok.opacity(0.16)))
                        .foregroundStyle(Theme.ok)
                }
            }

            if sec.isEOL {
                HStack(spacing: 8) {
                    Image(systemName: "clock.badge.exclamationmark.fill")
                        .foregroundStyle(Theme.danger)
                    Text(sec.eolDate.map { "End-of-Life version (since \($0)). This runtime cycle no longer receives security patches." } ?? "End-of-Life version. This runtime cycle no longer receives security patches.")
                        .font(.callout)
                        .foregroundStyle(.primary)
                }
                .padding(10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Theme.danger.opacity(0.12))
                .clipShape(RoundedRectangle(cornerRadius: 8))
            }

            if sec.advisories.isEmpty && !sec.isEOL {
                Text("No known CVEs found for \(tool.name) \(state.installedVersion ?? "") via OSV.dev.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            } else if !sec.advisories.isEmpty {
                VStack(spacing: 6) {
                    ForEach(sec.advisories) { adv in
                        HStack(alignment: .top, spacing: 10) {
                            Text(adv.severity.label.uppercased())
                                .font(.system(size: 9.5, weight: .bold))
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(Capsule().fill(severityColor(adv.severity).opacity(0.18)))
                                .foregroundStyle(severityColor(adv.severity))
                                .frame(minWidth: 62)

                            VStack(alignment: .leading, spacing: 3) {
                                HStack(spacing: 6) {
                                    Text(adv.id)
                                        .font(.system(.callout, design: .monospaced, weight: .semibold))
                                    if let fixed = adv.fixedVersion {
                                        Text("Fixed in \(fixed)")
                                            .font(.caption)
                                            .foregroundStyle(Theme.ok)
                                    }
                                }
                                Text(adv.summary)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                    .lineLimit(2)
                            }

                            Spacer(minLength: 6)

                            if let url = URL(string: adv.url) {
                                Button {
                                    NSWorkspace.shared.open(url)
                                } label: {
                                    Image(systemName: "arrow.up.right.square")
                                }
                                .buttonStyle(.borderless)
                                .help("Open advisory in browser")
                            }
                        }
                        .padding(8)
                        .background(Color(nsColor: .textBackgroundColor).opacity(0.55))
                        .clipShape(RoundedRectangle(cornerRadius: 8))
                    }
                }
                if sec.totalAdvisoryCount > sec.advisories.count {
                    Text("Showing top \(sec.advisories.count) of \(sec.totalAdvisoryCount) advisories.")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(nsColor: .controlBackgroundColor))
        .clipShape(RoundedRectangle(cornerRadius: 10))
    }

    private func severityColor(_ severity: AdvisorySeverity) -> Color {
        switch severity {
        case .critical, .high: return Theme.danger
        case .medium: return Theme.update
        case .low, .unknown: return Theme.info
        }
    }

    private func environmentDetails(tool: ToolItem, state: ToolRuntimeState) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Local Environment")
                .font(.headline)

            Grid(alignment: .leading, horizontalSpacing: 14, verticalSpacing: 6) {
                GridRow {
                    Text("Local Command").foregroundStyle(.secondary)
                    Text(tool.localCommand).font(.system(.body, design: .monospaced)).textSelection(.enabled)
                }
                GridRow {
                    Text("Binary Path").foregroundStyle(.secondary)
                    Text(state.binaryPath ?? "Not found in PATH").font(.system(.body, design: .monospaced)).textSelection(.enabled)
                }
                GridRow {
                    Text("Install Source").foregroundStyle(.secondary)
                    Text(state.installSourceHint ?? "-").font(.body)
                }
                if let checked = state.lastCheckedAt {
                    GridRow {
                        Text("Last Checked").foregroundStyle(.secondary)
                        Text(checked.formatted(date: .abbreviated, time: .shortened))
                    }
                }
            }
            .font(.callout)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(nsColor: .controlBackgroundColor))
        .clipShape(RoundedRectangle(cornerRadius: 10))
    }

    private func updateCommandCard(tool: ToolItem, state: ToolRuntimeState) -> some View {
        let effectiveCmd = editableCommandDraft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? state.suggestedUpdateCommand
            : editableCommandDraft

        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Update Command")
                    .font(.headline)
                Spacer()
                if state.suggestedUpdateCommand != editableCommandDraft && !state.suggestedUpdateCommand.isEmpty {
                    Button("Reset Suggested") {
                        editableCommandDraft = state.suggestedUpdateCommand
                    }
                    .buttonStyle(.plain)
                    .font(.caption)
                    .foregroundStyle(Color.accentColor)
                }
            }

            HStack(spacing: 8) {
                TextField("Enter update command...", text: $editableCommandDraft)
                    .textFieldStyle(.roundedBorder)
                    .font(.system(.body, design: .monospaced))

                Button {
                    store.copyToClipboard(effectiveCmd)
                    copiedFeedback = true
                    DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                        copiedFeedback = false
                    }
                } label: {
                    Label(copiedFeedback ? "Copied" : "Copy", systemImage: copiedFeedback ? "checkmark" : "doc.on.doc")
                }
                .disabled(effectiveCmd.isEmpty)

                Button {
                    Task {
                        await store.runUpdate(for: tool, customCommand: effectiveCmd)
                    }
                } label: {
                    if state.isUpdating {
                        ProgressView().controlSize(.small)
                    } else {
                        Label("Update Now", systemImage: "arrow.down.circle.fill")
                    }
                }
                .buttonStyle(.borderedProminent)
                .tint(state.status == .updateAvailable ? Theme.update : Theme.info)
                .disabled(effectiveCmd.isEmpty || state.isUpdating)
            }

            Text("Tip: Commands run via zsh with your login PATH (/opt/homebrew, ~/.local/bin, nvm, pyenv, etc.).")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding(14)
        .background(Color(nsColor: .controlBackgroundColor))
        .clipShape(RoundedRectangle(cornerRadius: 10))
    }

    private func updateLogCard(state: ToolRuntimeState) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Command Output Log")
                    .font(.headline)
                Spacer()
                if let ok = state.lastUpdateSucceeded {
                    Label(ok ? "Succeeded" : "Failed", systemImage: ok ? "checkmark.circle.fill" : "xmark.octagon.fill")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(ok ? Theme.ok : Theme.danger)
                }
            }

            ScrollView {
                Text(state.updateLog)
                    .font(.system(size: 12, design: .monospaced))
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(10)
            }
            .frame(minHeight: 140, maxHeight: 240)
            .background(Color(nsColor: .textBackgroundColor))
            .clipShape(RoundedRectangle(cornerRadius: 8))
        }
        .padding(14)
        .background(Color(nsColor: .controlBackgroundColor))
        .clipShape(RoundedRectangle(cornerRadius: 10))
    }

    private var settingsSheet: some View {
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                Text("VersionRadar Settings")
                    .font(.headline)
                SourceChip(text: "v\(Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0.0")")
                Spacer()
                Button("Done") { showSettingsSheet = false }
                    .keyboardShortcut(.defaultAction)
            }
            .padding(16)

            Divider()

            Form {
                Section("Automatic Checks") {
                    Picker("Background Check Interval", selection: $store.checkIntervalMinutes) {
                        Text("Manual only").tag(0)
                        Text("Every 1 hour").tag(60)
                        Text("Every 6 hours").tag(360)
                        Text("Every 24 hours").tag(1440)
                    }

                    Toggle("macOS notifications when updates are available", isOn: $store.notificationsEnabled)
                    Toggle("Check for CVEs & End-of-Life advisories (OSV.dev)", isOn: $store.securityChecksEnabled)
                }

                Section("Tool List") {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Reset to Default List")
                            Text("Restores the default presets: Node.js, npm, Python, pip, Homebrew, and Git.")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Button("Reset", role: .destructive) {
                            store.resetToDefaults()
                            showSettingsSheet = false
                        }
                    }
                }
            }
            .formStyle(.grouped)
        }
        .frame(width: 440, height: 320)
    }

    private var selectedTool: ToolItem? {
        store.tools.first { $0.id == selectedToolID }
    }

    private var filteredTools: [ToolItem] {
        let sorted = store.sortedTools(from: store.tools)
        return sorted.filter { tool in
            let st = store.state(for: tool)
            let matchesSearch = searchText.isEmpty ||
                tool.name.localizedCaseInsensitiveContains(searchText) ||
                tool.category.localizedCaseInsensitiveContains(searchText)
            guard matchesSearch else { return false }

            switch statusFilter {
            case .all: return true
            case .updates: return st.status == .updateAvailable
            case .upToDate: return st.status == .upToDate
            case .missing: return st.status == .notInstalled
            }
        }
    }

    private func consumePendingAutoDetect() {
        if store.pendingAutoDetect {
            store.pendingAutoDetect = false
            showAutoDetect = true
        }
    }

    private func consumePendingUninstall() {
        if let pending = store.pendingUninstallTool {
            store.pendingUninstallTool = nil
            selectedToolID = pending.id
            uninstallTool = pending
        }
    }

    private func consumePendingEditor() {
        if let pending = pendingEditorMode {
            editorMode = pending
            pendingEditorMode = nil
        }
    }

    private func sidebarSubtitle(for tool: ToolItem, state: ToolRuntimeState) -> String {
        switch state.status {
        case .checking: return "Checking..."
        case .updateAvailable: return "\(state.installedVersion ?? "?") → \(state.latestVersion ?? "?")"
        case .upToDate: return "\(state.installedVersion ?? "?") (Up to date)"
        case .notInstalled: return "Not installed"
        case .error(let msg): return "Error: \(msg)"
        case .idle: return tool.localCommand
        }
    }

    private func statusLabel(_ status: ToolCheckStatus) -> String {
        switch status {
        case .idle: return "Ready"
        case .checking: return "Checking..."
        case .upToDate: return "Up to Date"
        case .updateAvailable: return "Update Available"
        case .notInstalled: return "Not Installed"
        case .error: return "Check Failed"
        }
    }

    private func statusColor(_ status: ToolCheckStatus) -> Color {
        switch status {
        case .updateAvailable: return Theme.update
        case .upToDate: return Theme.ok
        case .error: return Theme.danger
        case .notInstalled: return .secondary
        case .checking, .idle: return .accentColor
        }
    }
}
