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
    @State private var isReleaseNotesExpanded = true
    @State private var launchAtLogin = LaunchAtLoginManager.shared.isEnabled
    @State private var launchAtLoginError: String?

    enum WindowFilter: String, CaseIterable, Identifiable {
        case all = "All"
        case updates = "Updates"
        case security = "Security"
        case upToDate = "Up to Date"

        var id: String { rawValue }
    }

    var body: some View {
        NavigationSplitView {
            sidebarContent
                .navigationSplitViewColumnWidth(min: 310, ideal: 345, max: 420)
        } detail: {
            detailContent
        }
        .frame(minWidth: 880, minHeight: 560)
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
                    launchAtLogin = LaunchAtLoginManager.shared.isEnabled
                    launchAtLoginError = nil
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
        .sheet(isPresented: $showSettingsSheet) {
            settingsSheet
        }
        .onAppear {
            consumePendingAutoDetect()
            consumePendingUninstall()
            consumePendingEditor()
            if selectedToolID == nil {
                selectedToolID = store.sortedTools(from: store.tools).first?.id
            }
            if let tool = selectedTool {
                editableCommandDraft = store.state(for: tool).suggestedUpdateCommand
                Task { await store.loadReleaseNotes(for: tool) }
            }
        }
        .onChange(of: store.pendingAutoDetect) { _, _ in
            consumePendingAutoDetect()
        }
        .onChange(of: store.pendingUninstallTool?.id) { _, _ in
            consumePendingUninstall()
        }
        .onChange(of: pendingEditorMode?.id) { _, _ in
            consumePendingEditor()
        }
        .onChange(of: selectedToolID) { _, newID in
            if let newID, let tool = store.tools.first(where: { $0.id == newID }) {
                editableCommandDraft = store.state(for: tool).suggestedUpdateCommand
                Task { await store.loadReleaseNotes(for: tool) }
            }
        }
    }

    // MARK: - Sidebar

    private var sidebarContent: some View {
        VStack(spacing: 0) {
            VStack(spacing: 10) {
                sidebarSummaryBanner

                HStack(spacing: 6) {
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(.secondary)
                    TextField("Search tools…", text: $searchText)
                        .textFieldStyle(.plain)
                        .font(.system(size: 12.5))
                    if !searchText.isEmpty {
                        Button {
                            searchText = ""
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .foregroundStyle(.secondary)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 10)
                .frame(height: 30)
                .background(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(Color.primary.opacity(0.06))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .strokeBorder(Color.primary.opacity(0.06), lineWidth: 1)
                )

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 4) {
                        ForEach(visibleWindowFilters) { f in
                            FilterChip(
                                title: f.rawValue,
                                count: filterCount(for: f),
                                isSelected: statusFilter == f,
                                badgeColor: f == .security ? Theme.danger : (f == .updates ? Theme.update : .secondary)
                            ) {
                                withAnimation(.easeOut(duration: 0.15)) { statusFilter = f }
                            }
                        }
                    }
                }
            }
            .padding(12)

            Divider().opacity(0.6)

            ScrollView {
                LazyVStack(spacing: 5) {
                    ForEach(filteredTools) { tool in
                        sidebarRow(tool)
                    }
                }
                .padding(10)
            }
        }
    }

    private var sidebarSummaryBanner: some View {
        let updates = store.updateAvailableCount
        let alerts = store.securityAlertCount
        let tint: Color = alerts > 0 ? Theme.danger : (updates > 0 ? Theme.update : Theme.ok)

        return HStack(spacing: 10) {
            AppGlyph(size: 30)

            VStack(alignment: .leading, spacing: 1) {
                HStack(spacing: 6) {
                    Text("VersionRadar")
                        .font(.system(size: 13.5, weight: .bold))
                    SourceChip(text: "v\(appVersion)")
                }
                Text(alerts > 0 ? "\(alerts) security \(alerts == 1 ? "alert" : "alerts")" : (updates > 0 ? "\(updates) \(updates == 1 ? "update" : "updates") available" : "All tools up to date"))
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(tint)
            }

            Spacer(minLength: 4)

            if updates > 0 {
                Button {
                    Task { await store.updateAll() }
                } label: {
                    if store.isUpdatingAll {
                        ProgressView().controlSize(.mini)
                    } else {
                        Text("Update All")
                    }
                }
                .buttonStyle(PillButtonStyle(fill: Theme.update, fontSize: 11))
                .disabled(store.isUpdatingAll)
            }
        }
        .padding(10)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(tint.opacity(0.10))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(tint.opacity(0.20), lineWidth: 1)
        )
    }

    private func sidebarRow(_ tool: ToolItem) -> some View {
        let st = store.state(for: tool)
        let isSelected = (selectedToolID == tool.id)

        return Button {
            selectedToolID = tool.id
        } label: {
            HStack(spacing: 10) {
                ToolIconBadge(symbol: tool.symbolName, color: statusColor(st.status), size: 30)

                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 6) {
                        Text(tool.name)
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(.primary)
                            .lineLimit(1)
                            .opacity(tool.isEnabled ? 1 : 0.5)
                        if !tool.isEnabled {
                            SourceChip(text: "Disabled")
                        } else if st.status == .skipped {
                            SourceChip(text: "Skipped")
                        }
                    }

                    Text(sidebarSubtitle(for: tool, state: st))
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundStyle(st.status == .updateAvailable ? Theme.update : Color.secondary)
                        .lineLimit(1)
                }

                Spacer(minLength: 6)

                if st.status == .checking || st.isUpdating {
                    ProgressView().controlSize(.small)
                } else if st.hasSecurityAlert {
                    Image(systemName: "exclamationmark.shield.fill")
                        .font(.system(size: 13))
                        .foregroundStyle(Theme.danger)
                } else if st.status == .updateAvailable {
                    Circle()
                        .fill(Theme.update)
                        .frame(width: 8, height: 8)
                } else if st.status == .upToDate {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 13))
                        .foregroundStyle(Theme.ok.opacity(0.85))
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .background(
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .fill(isSelected ? Theme.info.opacity(0.16) : Color.primary.opacity(0.03))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .strokeBorder(isSelected ? Theme.info.opacity(0.42) : Color.primary.opacity(0.05), lineWidth: 1)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    // MARK: - Detail Pane

    @ViewBuilder
    private var detailContent: some View {
        if let tool = selectedTool {
            let st = store.state(for: tool)
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    detailHeader(tool: tool, state: st)
                    versionCards(tool: tool, state: st)

                    if st.security.scanned || st.hasSecurityAlert {
                        securityAdvisoriesCard(tool: tool, state: st)
                    }

                    updateCommandCard(tool: tool, state: st)

                    if !st.updateLog.isEmpty {
                        updateLogCard(tool: tool, state: st)
                    }

                    if ReleaseNotesService.shared.githubRepo(for: tool) != nil || !tool.releaseNotesURL.isEmpty {
                        releaseNotesCard(tool: tool, state: st)
                    }

                    environmentDetails(tool: tool, state: st)
                }
                .padding(20)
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
                description: Text("Select a tool on the left to inspect versions, release notes, security advisories, and update commands.")
            )
        }
    }

    private func detailHeader(tool: ToolItem, state: ToolRuntimeState) -> some View {
        HStack(spacing: 14) {
            ToolIconBadge(symbol: tool.symbolName, color: statusColor(state.status), size: 46)

            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 8) {
                    Text(tool.name)
                        .font(.system(size: 20, weight: .bold))
                    SourceChip(text: tool.category)
                    if let hint = state.installSourceHint {
                        SourceChip(text: hint)
                    }
                }
                Text(tool.sourceKind.displayName + (tool.sourceParam.isEmpty ? "" : " · \(tool.sourceParam)"))
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
            }

            Spacer()

            HStack(spacing: 8) {
                HoverIconButton(systemName: "arrow.clockwise", help: "Check again", isBusy: state.status == .checking) {
                    Task { await store.checkTool(tool) }
                }

                Button {
                    editorMode = .edit(tool)
                } label: {
                    Label("Edit", systemImage: "slider.horizontal.3")
                }
                .buttonStyle(.bordered)
                .controlSize(.regular)

                if state.installedVersion != nil {
                    Button(role: .destructive) {
                        uninstallTool = tool
                    } label: {
                        Label("Uninstall…", systemImage: "trash")
                    }
                    .buttonStyle(.bordered)
                    .tint(Theme.danger)
                    .disabled(state.isUpdating)
                    .help(state.uninstallPlan.isBlockedSystemBinary ? "Protected macOS system binary" : "Uninstall \(tool.name) from this Mac")
                }
            }
        }
        .padding(16)
        .background(cardSurface)
    }

    private func versionCards(tool: ToolItem, state: ToolRuntimeState) -> some View {
        HStack(spacing: 12) {
            metricCard(
                title: "Installed Version",
                value: state.installedVersion ?? (state.status == .checking ? "Checking…" : "Not found"),
                accent: state.installedVersion == nil ? .secondary : .primary
            )

            metricCard(
                title: "Latest Version",
                value: state.latestVersion ?? (state.status == .checking ? "Checking…" : "—"),
                accent: state.status == .updateAvailable ? Theme.update : (state.status == .skipped ? Theme.info : Theme.ok)
            )

            metricCard(
                title: "Status",
                value: statusLabel(state.status),
                accent: statusColor(state.status)
            )
        }
    }

    private func metricCard(title: String, value: String, accent: Color) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(.secondary)
            Text(value)
                .font(.system(size: 18, weight: .semibold, design: .monospaced))
                .foregroundStyle(accent)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(cardSurface)
    }

    private func securityAdvisoriesCard(tool: ToolItem, state: ToolRuntimeState) -> some View {
        let sec = state.security
        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label("Security Advisories (CVE & EOL)", systemImage: state.hasSecurityAlert ? "exclamationmark.shield.fill" : "checkmark.shield.fill")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(state.hasSecurityAlert ? Theme.danger : Theme.ok)
                Spacer()
                if sec.totalAdvisoryCount > 0 {
                    Text("\(sec.totalAdvisoryCount) \(sec.totalAdvisoryCount == 1 ? "CVE" : "CVEs")")
                        .font(.system(size: 11, weight: .bold))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 2.5)
                        .background(Capsule().fill(Theme.danger.opacity(0.18)))
                        .foregroundStyle(Theme.danger)
                } else if !sec.isEOL {
                    Text("Clean")
                        .font(.system(size: 11, weight: .bold))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 2.5)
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
                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            }

            if sec.advisories.isEmpty && !sec.isEOL {
                Text("No known CVEs found for \(tool.name) \(state.installedVersion ?? "") via OSV.dev.")
                    .font(.system(size: 12.5))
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
                                        .font(.system(size: 12.5, weight: .semibold, design: .monospaced))
                                    if let fixed = adv.fixedVersion {
                                        Text("Fixed in \(fixed)")
                                            .font(.system(size: 11, weight: .medium))
                                            .foregroundStyle(Theme.ok)
                                    }
                                }
                                Text(adv.summary)
                                    .font(.system(size: 11.5))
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
                        .padding(9)
                        .background(Color.primary.opacity(0.04))
                        .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                    }
                }
                if sec.totalAdvisoryCount > sec.advisories.count {
                    Text("Showing top \(sec.advisories.count) of \(sec.totalAdvisoryCount) advisories.")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(cardSurface)
    }

    private func updateCommandCard(tool: ToolItem, state: ToolRuntimeState) -> some View {
        let effectiveCmd = editableCommandDraft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? state.suggestedUpdateCommand
            : editableCommandDraft

        return VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label("Update & Version Controls", systemImage: "arrow.down.circle")
                    .font(.system(size: 14, weight: .semibold))
                Spacer()
                if state.suggestedUpdateCommand != editableCommandDraft && !state.suggestedUpdateCommand.isEmpty {
                    Button("Reset Suggested") {
                        editableCommandDraft = state.suggestedUpdateCommand
                    }
                    .buttonStyle(.plain)
                    .font(.caption)
                    .foregroundStyle(Theme.info)
                }
            }

            HStack(spacing: 8) {
                TextField("Enter update command…", text: $editableCommandDraft)
                    .textFieldStyle(.roundedBorder)
                    .font(.system(size: 12.5, design: .monospaced))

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
                    store.openInTerminal(effectiveCmd)
                } label: {
                    Label("Terminal", systemImage: "terminal")
                }
                .disabled(effectiveCmd.isEmpty)
                .help("Run interactively in \(store.preferredTerminal.displayName) (ideal for sudo or prompts)")

                Button {
                    Task {
                        await store.runUpdate(for: tool, customCommand: effectiveCmd)
                    }
                } label: {
                    if state.isUpdating {
                        HStack(spacing: 5) {
                            ProgressView().controlSize(.mini)
                            Text("Updating…")
                        }
                    } else {
                        Label("Update Now", systemImage: "arrow.down.to.line")
                    }
                }
                .buttonStyle(
                    PillButtonStyle(
                        fill: state.status == .updateAvailable ? Theme.update : Theme.info,
                        foreground: state.status == .updateAvailable ? Theme.onPill : .white,
                        fontSize: 12
                    )
                )
                .disabled(effectiveCmd.isEmpty || state.isUpdating)
            }

            // Skip / Mute controls bar
            Divider().opacity(0.5)

            HStack(spacing: 12) {
                Toggle(
                    "Defer major updates",
                    isOn: Binding(
                        get: { tool.ignoreMajorUpdates },
                        set: { store.setIgnoreMajorUpdates($0, for: tool) }
                    )
                )
                .toggleStyle(.switch)
                .controlSize(.small)
                .font(.system(size: 12))

                Spacer()

                if let skipped = tool.skippedVersion, !skipped.isEmpty {
                    HStack(spacing: 6) {
                        Label("Skipped v\(skipped)", systemImage: "bell.slash.fill")
                            .font(.system(size: 11.5, weight: .medium))
                            .foregroundStyle(Theme.info)
                        Button("Clear Skip") {
                            store.clearSkippedVersion(for: tool)
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                    }
                } else if state.status == .updateAvailable, let latest = state.latestVersion {
                    Button {
                        store.skipVersion(latest, for: tool)
                    } label: {
                        Label("Skip v\(latest)", systemImage: "bell.slash")
                            .font(.system(size: 11.5))
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                    .help("Mute update alerts for v\(latest) until a newer release comes out")
                }
            }
        }
        .padding(16)
        .background(cardSurface)
    }

    private func releaseNotesCard(tool: ToolItem, state: ToolRuntimeState) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Button {
                    withAnimation(.easeOut(duration: 0.15)) {
                        isReleaseNotesExpanded.toggle()
                    }
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: isReleaseNotesExpanded ? "chevron.down" : "chevron.right")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundStyle(.secondary)
                        Label("Release Notes", systemImage: "doc.text.magnifyingglass")
                            .font(.system(size: 14, weight: .semibold))
                    }
                }
                .buttonStyle(.plain)

                if let entry = state.releaseNotes {
                    SourceChip(text: entry.tagName)
                    if let published = entry.publishedAt {
                        Text(published.formatted(date: .abbreviated, time: .omitted))
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                    }
                }

                Spacer()

                if ReleaseNotesService.shared.githubRepo(for: tool) != nil {
                    HoverIconButton(systemName: "arrow.clockwise", help: "Reload changelog", isBusy: state.isLoadingReleaseNotes) {
                        Task { await store.loadReleaseNotes(for: tool, force: true) }
                    }
                }

                let linkString = state.releaseNotes?.htmlURL ?? tool.releaseNotesURL
                if let url = URL(string: linkString), !linkString.isEmpty {
                    Button {
                        NSWorkspace.shared.open(url)
                    } label: {
                        Label("Open Website", systemImage: "safari")
                            .font(.system(size: 11.5))
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                }
            }

            if isReleaseNotesExpanded {
                if state.isLoadingReleaseNotes {
                    HStack(spacing: 8) {
                        ProgressView().controlSize(.small)
                        Text("Fetching latest release changelog from GitHub…")
                            .font(.system(size: 12))
                            .foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 6)
                } else if let entry = state.releaseNotes {
                    VStack(alignment: .leading, spacing: 6) {
                        if entry.title != entry.tagName {
                            Text(entry.title)
                                .font(.system(size: 13, weight: .semibold))
                        }
                        ScrollView {
                            Text(entry.body)
                                .font(.system(size: 12, design: .default))
                                .foregroundStyle(.primary.opacity(0.9))
                                .textSelection(.enabled)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        .frame(minHeight: 80, maxHeight: 200)
                        .padding(10)
                        .background(Color.black.opacity(0.18))
                        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                    }
                } else if let err = state.releaseNotesError {
                    Text(err)
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                }
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(cardSurface)
    }

    private func environmentDetails(tool: ToolItem, state: ToolRuntimeState) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("Local Environment", systemImage: "desktopcomputer")
                .font(.system(size: 14, weight: .semibold))

            Grid(alignment: .leading, horizontalSpacing: 16, verticalSpacing: 6) {
                GridRow {
                    Text("Local Command").foregroundStyle(.secondary)
                    Text(tool.localCommand).font(.system(size: 12.5, design: .monospaced)).textSelection(.enabled)
                }
                GridRow {
                    Text("Binary Path").foregroundStyle(.secondary)
                    Text(state.binaryPath ?? "Not found in PATH").font(.system(size: 12.5, design: .monospaced)).textSelection(.enabled)
                }
                GridRow {
                    Text("Install Source").foregroundStyle(.secondary)
                    Text(state.installSourceHint ?? "—").font(.system(size: 12.5))
                }
                if let checked = state.lastCheckedAt {
                    GridRow {
                        Text("Last Checked").foregroundStyle(.secondary)
                        Text(checked.formatted(date: .abbreviated, time: .shortened)).font(.system(size: 12.5))
                    }
                }
            }
            .font(.system(size: 12.5))
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(cardSurface)
    }

    private func updateLogCard(tool: ToolItem, state: ToolRuntimeState) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Label("Command Output Log", systemImage: "terminal")
                    .font(.system(size: 14, weight: .semibold))
                Spacer()
                if let ok = state.lastUpdateSucceeded {
                    Label(ok ? "Succeeded" : "Failed", systemImage: ok ? "checkmark.circle.fill" : "xmark.octagon.fill")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(ok ? Theme.ok : Theme.danger)
                }
            }

            if state.lastUpdateSucceeded == false, let reason = state.lastErrorSummary, !reason.isEmpty {
                HStack(alignment: .top, spacing: 8) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .foregroundStyle(Theme.danger)
                        .padding(.top, 1)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Why it failed")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(Theme.danger)
                        Text(reason)
                            .font(.system(size: 12))
                            .foregroundStyle(.primary)
                            .textSelection(.enabled)
                    }
                    Spacer(minLength: 6)
                    if !state.suggestedUpdateCommand.isEmpty {
                        Button {
                            store.openInTerminal(state.suggestedUpdateCommand)
                        } label: {
                            Label("Retry in Terminal", systemImage: "terminal")
                                .font(.system(size: 11))
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                    }
                }
                .padding(10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Theme.danger.opacity(0.12))
                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            }

            ScrollView {
                Text(state.updateLog)
                    .font(.system(size: 11.5, design: .monospaced))
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(10)
            }
            .frame(minHeight: 120, maxHeight: 220)
            .background(Color.black.opacity(0.22))
            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
        }
        .padding(16)
        .background(cardSurface)
    }

    // MARK: - Settings Sheet

    private var settingsSheet: some View {
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                AppGlyph(size: 26)
                Text("VersionRadar Settings")
                    .font(.headline)
                SourceChip(text: "v\(appVersion)")
                Spacer()
                Button("Done") { showSettingsSheet = false }
                    .keyboardShortcut(.defaultAction)
            }
            .padding(16)

            Divider()

            Form {
                Section("Startup & Terminal") {
                    Toggle("Launch VersionRadar at login", isOn: $launchAtLogin)
                        .onChange(of: launchAtLogin) { _, newValue in
                            let err = LaunchAtLoginManager.shared.setEnabled(newValue)
                            launchAtLoginError = err
                            if err != nil {
                                launchAtLogin = LaunchAtLoginManager.shared.isEnabled
                            }
                        }

                    Text(launchAtLoginError ?? LaunchAtLoginManager.shared.statusNote)
                        .font(.caption)
                        .foregroundStyle(launchAtLoginError != nil ? Theme.danger : .secondary)

                    Picker("Preferred Terminal", selection: $store.preferredTerminal) {
                        Text("Terminal.app").tag(PreferredTerminal.terminal)
                        Text(PreferredTerminal.isITermInstalled ? "iTerm2" : "iTerm2 (not installed)").tag(PreferredTerminal.iterm)
                    }
                }

                Section("Automatic Checks & Security") {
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
        .frame(width: 480, height: 430)
    }

    // MARK: - Helpers

    private var appVersion: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.1.0"
    }

    private var cardSurface: some View {
        RoundedRectangle(cornerRadius: 12, style: .continuous)
            .fill(Color.primary.opacity(0.04))
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(Color.primary.opacity(0.06), lineWidth: 1)
            )
    }

    private var selectedTool: ToolItem? {
        store.tools.first { $0.id == selectedToolID }
    }

    private var visibleWindowFilters: [WindowFilter] {
        if store.securityAlertCount > 0 {
            return [.all, .updates, .security, .upToDate]
        }
        return [.all, .updates, .upToDate]
    }

    private func filterCount(for filter: WindowFilter) -> Int {
        switch filter {
        case .all: return store.tools.count
        case .updates: return store.updateAvailableCount
        case .security: return store.securityAlertCount
        case .upToDate: return store.upToDateCount
        }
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
            case .security: return st.hasSecurityAlert
            case .upToDate: return st.status == .upToDate || st.status == .skipped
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
        case .checking: return "Checking…"
        case .updateAvailable: return "\(state.installedVersion ?? "?") → \(state.latestVersion ?? "?")"
        case .skipped: return "\(state.installedVersion ?? "?") (Skipped \(state.latestVersion ?? ""))"
        case .upToDate: return "\(state.installedVersion ?? "?") · Up to date"
        case .notInstalled: return "Not installed"
        case .error(let msg): return "Error: \(msg)"
        case .idle: return tool.localCommand
        }
    }

    private func statusLabel(_ status: ToolCheckStatus) -> String {
        switch status {
        case .idle: return "Ready"
        case .checking: return "Checking…"
        case .upToDate: return "Up to Date"
        case .updateAvailable: return "Update Available"
        case .skipped: return "Skipped"
        case .notInstalled: return "Not Installed"
        case .error: return "Check Failed"
        }
    }

    private func statusColor(_ status: ToolCheckStatus) -> Color {
        switch status {
        case .updateAvailable: return Theme.update
        case .upToDate: return Theme.ok
        case .skipped: return Theme.info
        case .error: return Theme.danger
        case .notInstalled: return .secondary
        case .checking, .idle: return Theme.info
        }
    }

    private func severityColor(_ severity: AdvisorySeverity) -> Color {
        switch severity {
        case .critical, .high: return Theme.danger
        case .medium: return Theme.update
        case .low, .unknown: return Theme.info
        }
    }
}
