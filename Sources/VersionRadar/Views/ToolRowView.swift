import AppKit
import SwiftUI

struct ToolRowView: View {
    let tool: ToolItem
    let state: ToolRuntimeState
    let onCheck: () -> Void
    let onUpdate: () -> Void
    let onRunInTerminal: (String) -> Void
    let onCopyCommand: (String) -> Void
    let onSkipVersion: (String) -> Void
    let onClearSkip: () -> Void
    let onEdit: () -> Void
    let onHide: () -> Void
    let onUninstall: () -> Void

    @State private var isHovering = false
    @State private var showLog = false

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 10) {
                ToolIconBadge(symbol: tool.symbolName, color: statusColor, size: 32)

                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 6) {
                        Text(tool.name)
                            .font(.system(size: 13, weight: .semibold))
                            .lineLimit(1)
                        if let hint = state.installSourceHint {
                            SourceChip(text: hint)
                        }
                        securityChip
                    }
                    versionLine
                }

                Spacer(minLength: 6)

                trailing
                moreMenu
            }

            if state.lastUpdateSucceeded == false, let reason = state.lastErrorSummary, !reason.isEmpty {
                HStack(alignment: .top, spacing: 6) {
                    Image(systemName: "info.circle.fill")
                        .font(.system(size: 10.5))
                        .foregroundStyle(Theme.danger)
                        .padding(.top, 1)
                    Text(reason)
                        .font(.system(size: 11))
                        .foregroundStyle(Theme.danger)
                        .lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 4)
                    Button(showLog ? "Hide log" : "Log") {
                        showLog.toggle()
                    }
                    .buttonStyle(.plain)
                    .font(.system(size: 10.5, weight: .semibold))
                    .foregroundStyle(.secondary)
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 6)
                .background(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(Theme.danger.opacity(0.10))
                )
            }

            if showLog && !state.updateLog.isEmpty {
                logView
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 9)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(rowFill)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(Color.primary.opacity(0.06), lineWidth: 1)
        )
        .contentShape(Rectangle())
        .onHover { isHovering = $0 }
        .animation(.easeOut(duration: 0.15), value: isHovering)
        .onChange(of: state.isUpdating) { _, updating in
            if updating { showLog = true }
        }
    }

    // MARK: - Pieces

    @ViewBuilder
    private var versionLine: some View {
        let mono = Font.system(size: 11, design: .monospaced)
        switch state.status {
        case .checking:
            Text("Checking…")
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
        case .updateAvailable:
            HStack(spacing: 4) {
                Text(state.installedVersion ?? "?")
                    .font(mono)
                    .foregroundStyle(.secondary)
                Image(systemName: "arrow.right")
                    .font(.system(size: 8, weight: .bold))
                    .foregroundStyle(.tertiary)
                Text(state.latestVersion ?? "?")
                    .font(mono.weight(.semibold))
                    .foregroundStyle(Theme.update)
            }
        case .skipped:
            HStack(spacing: 5) {
                Text(state.installedVersion ?? "?")
                    .font(mono)
                    .foregroundStyle(.secondary)
                Text("Skipped \(state.latestVersion ?? "")")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(Theme.info)
            }
        case .upToDate:
            HStack(spacing: 5) {
                Text(state.installedVersion ?? "?")
                    .font(mono)
                    .foregroundStyle(.secondary)
                Text("Up to date")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(Theme.ok)
            }
        case .notInstalled:
            Text(state.latestVersion.map { "Not installed · latest \($0)" } ?? "Not installed")
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
        case .error(let msg):
            Text(msg)
                .font(.system(size: 11))
                .foregroundStyle(Theme.danger)
                .lineLimit(1)
                .help(msg)
        case .idle:
            Text(tool.localCommand)
                .font(mono)
                .foregroundStyle(.secondary)
        }
    }

    @ViewBuilder
    private var trailing: some View {
        if state.isUpdating {
            HStack(spacing: 6) {
                ProgressView().controlSize(.small)
                Text("Updating…")
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
            }
        } else if state.status == .checking {
            ProgressView().controlSize(.small)
        } else if state.lastUpdateSucceeded == false {
            Button {
                showLog.toggle()
            } label: {
                Label("Failed", systemImage: "exclamationmark.triangle.fill")
            }
            .buttonStyle(PillButtonStyle(fill: Theme.danger.opacity(0.18), foreground: Theme.danger))
            .help(state.lastErrorSummary ?? "Update failed — click to view log")
        } else if state.status == .updateAvailable && !state.suggestedUpdateCommand.isEmpty {
            Button("Update", action: onUpdate)
                .buttonStyle(PillButtonStyle(fill: Theme.update))
                .help("Runs: \(state.suggestedUpdateCommand)")
        } else {
            switch state.status {
            case .upToDate:
                Image(systemName: "checkmark.circle.fill")
                    .font(.system(size: 15))
                    .foregroundStyle(Theme.ok)
            case .skipped:
                Image(systemName: "bell.slash.fill")
                    .font(.system(size: 13))
                    .foregroundStyle(Theme.info)
                    .help("Update muted for v\(state.latestVersion ?? "")")
            case .error(let msg):
                Image(systemName: "exclamationmark.triangle.fill")
                    .font(.system(size: 13))
                    .foregroundStyle(Theme.danger)
                    .help(msg)
            case .notInstalled:
                Image(systemName: "minus.circle")
                    .font(.system(size: 14))
                    .foregroundStyle(.tertiary)
            default:
                EmptyView()
            }
        }
    }

    private var moreMenu: some View {
        Menu {
            if !state.suggestedUpdateCommand.isEmpty {
                Button {
                    onRunInTerminal(state.suggestedUpdateCommand)
                } label: {
                    Label("Run update in Terminal", systemImage: "terminal")
                }
                Button {
                    onCopyCommand(state.suggestedUpdateCommand)
                } label: {
                    Label("Copy update command", systemImage: "doc.on.doc")
                }
            }
            if state.status == .updateAvailable, let latest = state.latestVersion {
                Button {
                    onSkipVersion(latest)
                } label: {
                    Label("Skip v\(latest)", systemImage: "bell.slash")
                }
            } else if state.status == .skipped || tool.skippedVersion != nil {
                Button(action: onClearSkip) {
                    Label("Clear skipped version", systemImage: "bell")
                }
            }
            Button(action: onCheck) {
                Label("Check again", systemImage: "arrow.clockwise")
            }
            if !state.updateLog.isEmpty {
                Button {
                    showLog.toggle()
                } label: {
                    Label(showLog ? "Hide log" : "Show log", systemImage: "text.alignleft")
                }
            }
            if let url = URL(string: tool.releaseNotesURL), !tool.releaseNotesURL.isEmpty {
                Button {
                    NSWorkspace.shared.open(url)
                } label: {
                    Label("Open release notes", systemImage: "safari")
                }
            }
            Divider()
            Button(action: onEdit) {
                Label("Edit…", systemImage: "slider.horizontal.3")
            }
            Button(action: onHide) {
                Label("Hide from list", systemImage: "eye.slash")
            }
            if state.installedVersion != nil && !state.uninstallPlan.isBlockedSystemBinary {
                Button(role: .destructive, action: onUninstall) {
                    Label("Uninstall from Mac…", systemImage: "trash")
                }
            }
        } label: {
            Image(systemName: "ellipsis")
                .font(.system(size: 12, weight: .semibold))
                .frame(width: 22, height: 22)
                .contentShape(Rectangle())
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .fixedSize()
        .opacity(isHovering ? 1 : 0.45)
        .help("More options")
    }

    private var logView: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text("Output")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(.secondary)
                Spacer()
                Button {
                    showLog = false
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 9, weight: .bold))
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
            }
            ScrollView {
                Text(state.updateLog)
                    .font(.system(size: 10.5, design: .monospaced))
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .frame(maxHeight: 110)
        }
        .padding(8)
        .background(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(Color.black.opacity(0.18))
        )
    }

    @ViewBuilder
    private var securityChip: some View {
        let cveCount = state.security.totalAdvisoryCount
        if cveCount > 0 {
            let ids = state.security.advisories.prefix(3).map(\.id).joined(separator: ", ")
            HStack(spacing: 3) {
                Image(systemName: "exclamationmark.shield.fill")
                    .font(.system(size: 8.5, weight: .bold))
                Text("\(cveCount) \(cveCount == 1 ? "CVE" : "CVEs")")
            }
            .font(.system(size: 9.5, weight: .bold))
            .padding(.horizontal, 6)
            .padding(.vertical, 1.5)
            .background(Capsule().fill(Theme.danger.opacity(0.20)))
            .foregroundStyle(Theme.danger)
            .help("Known vulnerabilities: \(ids)")
        } else if state.security.isEOL {
            Text("EOL")
                .font(.system(size: 9.5, weight: .bold))
                .padding(.horizontal, 6)
                .padding(.vertical, 1.5)
                .background(Capsule().fill(Theme.danger.opacity(0.18)))
                .foregroundStyle(Theme.danger)
                .help(state.security.eolDate.map { "End-of-Life since \($0)" } ?? "End-of-Life runtime version")
        }
    }

    private var statusColor: Color {
        switch state.status {
        case .updateAvailable: return Theme.update
        case .upToDate: return Theme.ok
        case .skipped: return Theme.info
        case .error: return Theme.danger
        case .notInstalled: return .secondary
        case .checking, .idle: return Theme.info
        }
    }

    private var rowFill: Color {
        if state.status == .updateAvailable {
            return Theme.update.opacity(isHovering ? 0.14 : 0.08)
        }
        return Color.primary.opacity(isHovering ? 0.08 : 0.04)
    }
}
