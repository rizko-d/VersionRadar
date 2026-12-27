import SwiftUI

struct UninstallSheet: View {
    let tool: ToolItem
    let state: ToolRuntimeState
    let onRunInApp: (String, Bool) -> Void
    let onOpenInTerminal: (String) -> Void
    let onRemoveFromListOnly: () -> Void
    let onCopyCommand: (String) -> Void

    @Environment(\.dismiss) private var dismiss

    @State private var commandDraft: String
    @State private var removeFromListAfter = false
    @State private var copiedFeedback = false

    init(
        tool: ToolItem,
        state: ToolRuntimeState,
        onRunInApp: @escaping (String, Bool) -> Void,
        onOpenInTerminal: @escaping (String) -> Void,
        onRemoveFromListOnly: @escaping () -> Void,
        onCopyCommand: @escaping (String) -> Void
    ) {
        self.tool = tool
        self.state = state
        self.onRunInApp = onRunInApp
        self.onOpenInTerminal = onOpenInTerminal
        self.onRemoveFromListOnly = onRemoveFromListOnly
        self.onCopyCommand = onCopyCommand
        _commandDraft = State(initialValue: state.uninstallPlan.command)
    }

    private var plan: UninstallPlan { state.uninstallPlan }

    private var effectiveCommand: String {
        commandDraft.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var needsTerminal: Bool {
        plan.requiresTerminal || effectiveCommand.contains("sudo ")
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
            Divider()
            content
            Divider()
            footer
        }
        .frame(width: 540)
    }

    private var header: some View {
        HStack(spacing: 12) {
            ToolIconBadge(symbol: tool.symbolName, color: Theme.danger, size: 38)
            VStack(alignment: .leading, spacing: 2) {
                Text("Uninstall \(tool.name)")
                    .font(.system(size: 15, weight: .bold))
                HStack(spacing: 6) {
                    if let version = state.installedVersion {
                        Text("v\(version)")
                            .font(.system(size: 11, design: .monospaced))
                            .foregroundStyle(.secondary)
                    }
                    if let hint = state.installSourceHint {
                        SourceChip(text: hint)
                    }
                }
            }
            Spacer()
        }
        .padding(16)
    }

    private var content: some View {
        VStack(alignment: .leading, spacing: 14) {
            if let path = state.binaryPath {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Binary Location")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                    Text(path)
                        .font(.system(size: 12, design: .monospaced))
                        .textSelection(.enabled)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(Color(nsColor: .controlBackgroundColor))
                        .clipShape(RoundedRectangle(cornerRadius: 8))
                }
            }

            if let note = plan.cautionNote {
                HStack(alignment: .top, spacing: 10) {
                    Image(systemName: plan.isBlockedSystemBinary ? "lock.shield.fill" : "exclamationmark.triangle.fill")
                        .font(.system(size: 15))
                        .foregroundStyle(plan.isBlockedSystemBinary ? Theme.danger : Theme.update)
                        .padding(.top, 1)
                    Text(note)
                        .font(.callout)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background((plan.isBlockedSystemBinary ? Theme.danger : Theme.update).opacity(0.12))
                .clipShape(RoundedRectangle(cornerRadius: 8))
            }

            if !plan.isBlockedSystemBinary {
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text("Uninstall Command")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.secondary)
                        Spacer()
                        if needsTerminal && !effectiveCommand.isEmpty {
                            Label("Runs in Terminal", systemImage: "terminal.fill")
                                .font(.caption2.weight(.semibold))
                                .foregroundStyle(Theme.info)
                        }
                    }

                    HStack(spacing: 8) {
                        TextField("Enter uninstall command…", text: $commandDraft)
                            .textFieldStyle(.roundedBorder)
                            .font(.system(size: 12, design: .monospaced))

                        Button {
                            onCopyCommand(effectiveCommand)
                            copiedFeedback = true
                            DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                                copiedFeedback = false
                            }
                        } label: {
                            Label(copiedFeedback ? "Copied" : "Copy", systemImage: copiedFeedback ? "checkmark" : "doc.on.doc")
                        }
                        .disabled(effectiveCommand.isEmpty)
                    }
                }

                if !needsTerminal && !effectiveCommand.isEmpty {
                    Toggle("Remove \(tool.name) from VersionRadar list after uninstall", isOn: $removeFromListAfter)
                        .font(.callout)
                }
            }
        }
        .padding(16)
    }

    private var footer: some View {
        HStack(spacing: 8) {
            Button("Remove from List Only") {
                onRemoveFromListOnly()
                dismiss()
            }
            .help("Stops tracking \(tool.name) in VersionRadar without uninstalling it from your Mac")

            Spacer()

            Button("Cancel") { dismiss() }
                .keyboardShortcut(.cancelAction)

            if !plan.isBlockedSystemBinary && !effectiveCommand.isEmpty {
                if needsTerminal {
                    Button {
                        onOpenInTerminal(effectiveCommand)
                        dismiss()
                    } label: {
                        Label("Open in Terminal", systemImage: "terminal.fill")
                    }
                    .buttonStyle(PillButtonStyle(fill: Theme.danger, foreground: .white, fontSize: 12))
                    .keyboardShortcut(.defaultAction)
                } else {
                    Button {
                        onOpenInTerminal(effectiveCommand)
                        dismiss()
                    } label: {
                        Label("Terminal", systemImage: "terminal")
                    }
                    .help("Run interactively in Terminal instead")

                    Button(role: .destructive) {
                        onRunInApp(effectiveCommand, removeFromListAfter)
                        dismiss()
                    } label: {
                        Label("Uninstall Now", systemImage: "trash.fill")
                    }
                    .buttonStyle(PillButtonStyle(fill: Theme.danger, foreground: .white, fontSize: 12))
                }
            }
        }
        .padding(16)
    }
}
