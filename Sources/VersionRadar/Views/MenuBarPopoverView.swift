import AppKit
import SwiftUI

struct MenuBarPopoverView: View {
    @Bindable var store: ToolStore
    let onOpenWindow: (ToolEditorSheet.Mode?) -> Void

    @State private var searchText = ""
    @State private var isSearching = false
    @State private var filter: Filter = .all
    @State private var toast: String?
    @FocusState private var searchFocused: Bool

    enum Filter: CaseIterable, Identifiable {
        case all, updates, security, upToDate

        var id: Self { self }

        var title: String {
            switch self {
            case .all: return "All"
            case .updates: return "Updates"
            case .security: return "Security"
            case .upToDate: return "Up to Date"
            }
        }
    }

    private let rowHeight: CGFloat = 56
    private let maxListHeight: CGFloat = 400

    var body: some View {
        VStack(spacing: 0) {
            header
                .padding(.horizontal, 14)
                .padding(.top, 14)
                .padding(.bottom, 12)

            statusBanner
                .padding(.horizontal, 12)
                .padding(.bottom, 10)

            controls
                .padding(.horizontal, 12)
                .padding(.bottom, 8)

            Divider().opacity(0.6)

            list

            Divider().opacity(0.6)

            footer
        }
        .frame(width: 436)
        .onChange(of: store.firstRunDetectedCount) { _, count in
            if count > 0 { showToast("\(count) \(count == 1 ? "tool" : "tools") auto-detected") }
        }
        .overlay(alignment: .bottom) {
            if let toast {
                Label(toast, systemImage: "checkmark.circle.fill")
                    .font(.system(size: 12, weight: .medium))
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    .background(Capsule().fill(.regularMaterial))
                    .overlay(Capsule().strokeBorder(Color.primary.opacity(0.08)))
                    .shadow(color: .black.opacity(0.2), radius: 8, y: 3)
                    .padding(.bottom, 52)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
    }

    // MARK: - Header

    private var header: some View {
        HStack(spacing: 10) {
            AppGlyph(size: 32)

            VStack(alignment: .leading, spacing: 1) {
                HStack(spacing: 6) {
                    Text("VersionRadar")
                        .font(.system(size: 14, weight: .bold))
                    SourceChip(text: "v\(appVersion)")
                }
                TimelineView(.periodic(from: .now, by: 10)) { context in
                    Text(lastCheckedText(now: context.date))
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                }
            }

            Spacer()

            HoverIconButton(systemName: "arrow.clockwise", help: "Check all", isBusy: store.isCheckingAll) {
                Task { await store.checkAll(notifyIfFound: false) }
            }
            HoverIconButton(systemName: "wand.and.stars", help: "Auto-detect installed tools") {
                openAutoDetect()
            }
            HoverIconButton(systemName: "plus", help: "Add tool") {
                onOpenWindow(.add)
            }
        }
    }

    private var appVersion: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.1.0"
    }

    private func lastCheckedText(now: Date) -> String {
        if store.isCheckingAll { return "Checking for updates…" }
        guard let last = store.lastGlobalCheck else { return "Not checked yet" }
        return "Checked \(RelativeTime.string(last, now: now))"
    }

    // MARK: - Banner

    @ViewBuilder
    private var statusBanner: some View {
        let count = store.updateAvailableCount
        let secCount = store.securityAlertCount
        let firstLoad = store.lastGlobalCheck == nil && store.isCheckingAll
        let tint: Color = firstLoad ? Theme.info : (secCount > 0 ? Theme.danger : (count > 0 ? Theme.update : Theme.ok))

        HStack(spacing: 10) {
            ZStack {
                if firstLoad {
                    ProgressView().controlSize(.small)
                } else {
                    Image(systemName: secCount > 0 ? "exclamationmark.shield.fill" : (count > 0 ? "arrow.down.circle.fill" : "checkmark.seal.fill"))
                        .font(.system(size: 20))
                        .foregroundStyle(tint)
                }
            }
            .frame(width: 24)

            VStack(alignment: .leading, spacing: 1) {
                Text(bannerTitle(count: count, secCount: secCount, firstLoad: firstLoad))
                    .font(.system(size: 13, weight: .semibold))
                Text(bannerSubtitle(count: count, secCount: secCount, firstLoad: firstLoad))
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            Spacer(minLength: 6)

            if count > 0 && !firstLoad {
                Button {
                    Task { await store.updateAll() }
                } label: {
                    if store.isUpdatingAll {
                        HStack(spacing: 5) {
                            ProgressView().controlSize(.mini)
                            Text("Updating…")
                        }
                    } else {
                        Label("Update All", systemImage: "arrow.down.to.line")
                    }
                }
                .buttonStyle(PillButtonStyle(fill: Theme.update))
                .disabled(store.isUpdatingAll)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(tint.opacity(0.12))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(tint.opacity(0.22), lineWidth: 1)
        )
    }

    private func bannerTitle(count: Int, secCount: Int, firstLoad: Bool) -> String {
        if firstLoad { return "Checking versions…" }
        if secCount > 0 && count > 0 {
            return "\(count) \(count == 1 ? "update" : "updates") · \(secCount) security \(secCount == 1 ? "alert" : "alerts")"
        }
        if secCount > 0 {
            return "\(secCount) security \(secCount == 1 ? "alert" : "alerts") detected"
        }
        if count > 0 {
            return "\(count) \(count == 1 ? "update" : "updates") available"
        }
        return "All up to date"
    }

    private func bannerSubtitle(count: Int, secCount: Int, firstLoad: Bool) -> String {
        if firstLoad { return "Fetching latest versions online" }
        if store.isUpdatingAll { return "Running updates one by one" }
        if secCount > 0 { return "Open Dashboard for CVE & EOL details" }
        if count > 0 { return "Update individually or all at once" }
        return "\(store.upToDateCount) \(store.upToDateCount == 1 ? "tool" : "tools") up to date"
    }

    // MARK: - Controls

    private var controls: some View {
        HStack(spacing: 4) {
            if isSearching {
                HStack(spacing: 6) {
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(.secondary)
                    TextField("Search tools…", text: $searchText)
                        .textFieldStyle(.plain)
                        .font(.system(size: 12.5))
                        .focused($searchFocused)
                        .onExitCommand { closeSearch() }
                    Button(action: closeSearch) {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(.secondary)
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 9)
                .frame(height: 28)
                .background(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(Color.primary.opacity(0.07))
                )
            } else {
                ForEach(visibleFilters) { f in
                    FilterChip(
                        title: f.title,
                        count: count(for: f),
                        isSelected: filter == f,
                        badgeColor: f == .security ? Theme.danger : (f == .updates ? Theme.update : .secondary)
                    ) {
                        withAnimation(.easeOut(duration: 0.15)) { filter = f }
                    }
                }
                Spacer()
                HoverIconButton(systemName: "magnifyingglass", help: "Search tools") {
                    isSearching = true
                    DispatchQueue.main.async { searchFocused = true }
                }
            }
        }
        .frame(height: 28)
    }

    private func closeSearch() {
        searchText = ""
        isSearching = false
    }

    private var visibleFilters: [Filter] {
        if store.securityAlertCount > 0 {
            return [.all, .updates, .security, .upToDate]
        }
        return [.all, .updates, .upToDate]
    }

    private func count(for filter: Filter) -> Int {
        switch filter {
        case .all: return store.enabledTools.count
        case .updates: return store.updateAvailableCount
        case .security: return store.securityAlertCount
        case .upToDate: return store.upToDateCount
        }
    }

    // MARK: - List

    @ViewBuilder
    private var list: some View {
        let items = filteredTools
        if items.isEmpty {
            emptyState
                .frame(maxWidth: .infinity)
                .frame(height: 170)
        } else {
            ScrollView {
                LazyVStack(spacing: 6) {
                    ForEach(items) { tool in
                        ToolRowView(
                            tool: tool,
                            state: store.state(for: tool),
                            onCheck: { Task { await store.checkTool(tool) } },
                            onUpdate: { Task { await store.runUpdate(for: tool) } },
                            onRunInTerminal: { cmd in
                                store.openInTerminal(cmd)
                                showToast("Opened in \(store.preferredTerminal.displayName)")
                            },
                            onCopyCommand: { cmd in
                                store.copyToClipboard(cmd)
                                showToast("Command copied")
                            },
                            onSkipVersion: { version in
                                store.skipVersion(version, for: tool)
                                showToast("Skipped v\(version)")
                            },
                            onClearSkip: {
                                store.clearSkippedVersion(for: tool)
                                showToast("Skip cleared")
                            },
                            onEdit: { onOpenWindow(.edit(tool)) },
                            onHide: {
                                var hidden = tool
                                hidden.isEnabled = false
                                store.updateTool(hidden)
                                showToast("\(tool.name) hidden")
                            },
                            onUninstall: {
                                store.pendingUninstallTool = tool
                                onOpenWindow(nil)
                            }
                        )
                    }
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
            }
            .frame(height: min(CGFloat(items.count) * rowHeight + 20, maxListHeight))
        }
    }

    @ViewBuilder
    private var emptyState: some View {
        VStack(spacing: 8) {
            if !searchText.isEmpty {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 26))
                    .foregroundStyle(.tertiary)
                Text("No results for “\(searchText)”")
                    .font(.system(size: 12.5))
                    .foregroundStyle(.secondary)
            } else if filter == .updates {
                Image(systemName: "checkmark.seal.fill")
                    .font(.system(size: 28))
                    .foregroundStyle(Theme.ok)
                Text("No updates available")
                    .font(.system(size: 13, weight: .semibold))
                Text("All tracked tools are up to date.")
                    .font(.system(size: 11.5))
                    .foregroundStyle(.secondary)
            } else {
                Image(systemName: "tray")
                    .font(.system(size: 26))
                    .foregroundStyle(.tertiary)
                Text("No tools in this list yet")
                    .font(.system(size: 12.5))
                    .foregroundStyle(.secondary)
                HStack(spacing: 8) {
                    Button {
                        openAutoDetect()
                    } label: {
                        Label("Auto-Detect", systemImage: "wand.and.stars")
                    }
                    .buttonStyle(PillButtonStyle(fill: Theme.info, foreground: .white))
                    Button("Add Manually") { onOpenWindow(.add) }
                        .buttonStyle(PillButtonStyle(fill: Color.primary.opacity(0.1), foreground: .primary))
                }
            }
        }
    }

    // MARK: - Footer

    private var footer: some View {
        HStack {
            Button {
                onOpenWindow(nil)
            } label: {
                Label("Open Dashboard", systemImage: "macwindow")
            }
            .buttonStyle(.plain)
            .font(.system(size: 12, weight: .medium))
            .foregroundStyle(.secondary)

            Spacer()

            Button("Quit") {
                NSApplication.shared.terminate(nil)
            }
            .buttonStyle(.plain)
            .font(.system(size: 12))
            .foregroundStyle(.secondary)
            .keyboardShortcut("q")
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
    }

    // MARK: - Helpers

    private func openAutoDetect() {
        store.pendingAutoDetect = true
        onOpenWindow(nil)
    }

    private func showToast(_ message: String) {
        withAnimation(.spring(duration: 0.3)) { toast = message }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.6) {
            if toast == message {
                withAnimation(.easeOut(duration: 0.25)) { toast = nil }
            }
        }
    }

    private var filteredTools: [ToolItem] {
        store.sortedTools(from: store.enabledTools).filter { tool in
            let st = store.state(for: tool)
            if !searchText.isEmpty &&
                !tool.name.localizedCaseInsensitiveContains(searchText) &&
                !tool.category.localizedCaseInsensitiveContains(searchText) {
                return false
            }
            switch filter {
            case .all: return true
            case .updates: return st.status == .updateAvailable
            case .security: return st.hasSecurityAlert
            case .upToDate: return st.status == .upToDate || st.status == .skipped
            }
        }
    }
}
