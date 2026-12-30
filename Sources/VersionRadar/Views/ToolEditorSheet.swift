import SwiftUI

struct ToolEditorSheet: View {
    enum Mode: Identifiable {
        case add
        case edit(ToolItem)

        var id: String {
            switch self {
            case .add: return "add"
            case .edit(let tool): return "edit-\(tool.id.uuidString)"
            }
        }
    }

    let mode: Mode
    let existingToolNames: Set<String>
    let onSave: (ToolItem) -> Void
    let onDelete: ((ToolItem) -> Void)?

    @Environment(\.dismiss) private var dismiss

    @State private var selectedTab: Int = 0
    @State private var name: String = ""
    @State private var category: String = "CLI Tool"
    @State private var symbolName: String = "terminal.fill"
    @State private var localCommand: String = ""
    @State private var localVersionRegex: String = ""
    @State private var sourceKind: VersionSourceKind = .homebrewFormula
    @State private var sourceParam: String = ""
    @State private var sourceSecondaryParam: String = ""
    @State private var updateCommand: String = ""
    @State private var uninstallCommand: String = ""
    @State private var releaseNotesURL: String = ""
    @State private var isEnabled: Bool = true
    @State private var ignoreMajorUpdates: Bool = false
    @State private var skippedVersion: String? = nil

    @State private var localTestOutput: String = ""
    @State private var isTestingLocal = false
    @State private var latestTestOutput: String = ""
    @State private var isTestingLatest = false

    private let symbolOptions = [
        "terminal.fill", "hexagon.fill", "shippingbox.fill", "cube.box.fill",
        "chevron.left.forwardslash.chevron.right", "mug.fill", "arrow.triangle.branch",
        "hare.fill", "bolt.fill", "cpu", "gearshape.2.fill", "diamond.fill",
        "curlybraces", "wand.and.stars", "sparkles", "wrench.and.screwdriver.fill"
    ]

    private let categories = ["Runtime", "Package Manager", "CLI Tool", "AI CLI", "Custom"]

    init(
        mode: Mode,
        existingToolNames: Set<String>,
        onSave: @escaping (ToolItem) -> Void,
        onDelete: ((ToolItem) -> Void)? = nil
    ) {
        self.mode = mode
        self.existingToolNames = existingToolNames
        self.onSave = onSave
        self.onDelete = onDelete

        if case .edit(let tool) = mode {
            _selectedTab = State(initialValue: 1)
            _name = State(initialValue: tool.name)
            _category = State(initialValue: tool.category)
            _symbolName = State(initialValue: tool.symbolName)
            _localCommand = State(initialValue: tool.localCommand)
            _localVersionRegex = State(initialValue: tool.localVersionRegex)
            _sourceKind = State(initialValue: tool.sourceKind)
            _sourceParam = State(initialValue: tool.sourceParam)
            _sourceSecondaryParam = State(initialValue: tool.sourceSecondaryParam)
            _updateCommand = State(initialValue: tool.updateCommand)
            _uninstallCommand = State(initialValue: tool.uninstallCommand)
            _releaseNotesURL = State(initialValue: tool.releaseNotesURL)
            _isEnabled = State(initialValue: tool.isEnabled)
            _ignoreMajorUpdates = State(initialValue: tool.ignoreMajorUpdates)
            _skippedVersion = State(initialValue: tool.skippedVersion)
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            header

            Divider()

            if case .add = mode {
                Picker("", selection: $selectedTab) {
                    Text("Preset Catalog").tag(0)
                    Text("Custom Tool").tag(1)
                }
                .pickerStyle(.segmented)
                .padding(.horizontal, 16)
                .padding(.top, 12)
            }

            if selectedTab == 0, case .add = mode {
                presetsView
            } else {
                customFormView
            }

            Divider()

            footer
        }
        .frame(width: 560, height: 590)
    }

    private var header: some View {
        HStack {
            Text(isEditing ? "Edit Tool" : "Add New Tool")
                .font(.headline)
            Spacer()
            if case .edit(let tool) = mode, let onDelete {
                Button(role: .destructive) {
                    onDelete(tool)
                    dismiss()
                } label: {
                    Label("Delete", systemImage: "trash")
                }
                .buttonStyle(.bordered)
                .tint(.red)
                .controlSize(.small)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
    }

    private var presetsView: some View {
        let allPresets = PresetCatalog.defaultTools + PresetCatalog.additionalPresets
        return ScrollView {
            LazyVStack(spacing: 8) {
                ForEach(allPresets) { preset in
                    let alreadyAdded = existingToolNames.contains(preset.name.lowercased())
                    HStack(spacing: 12) {
                        ZStack {
                            RoundedRectangle(cornerRadius: 8)
                                .fill(Color.accentColor.opacity(0.14))
                                .frame(width: 34, height: 34)
                            Image(systemName: preset.symbolName)
                                .foregroundStyle(Color.accentColor)
                        }

                        VStack(alignment: .leading, spacing: 2) {
                            HStack(spacing: 6) {
                                Text(preset.name)
                                    .font(.body.weight(.semibold))
                                Text(preset.category)
                                    .font(.caption2)
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 1)
                                    .background(Color.secondary.opacity(0.14))
                                    .clipShape(Capsule())
                            }
                            Text("\(preset.localCommand)  •  \(preset.sourceKind.displayName)")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }

                        Spacer()

                        if alreadyAdded {
                            Label("Added", systemImage: "checkmark.circle.fill")
                                .font(.caption)
                                .foregroundStyle(.green)
                        } else {
                            Button("Add") {
                                onSave(preset)
                                dismiss()
                            }
                            .buttonStyle(.borderedProminent)
                            .controlSize(.small)
                        }
                    }
                    .padding(10)
                    .background(Color(nsColor: .controlBackgroundColor))
                    .clipShape(RoundedRectangle(cornerRadius: 10))
                }
            }
            .padding(16)
        }
    }

    private var customFormView: some View {
        Form {
            Section("Identity") {
                TextField("Tool Name (e.g. Bun, TypeScript, FFmpeg)", text: $name)

                Picker("Category", selection: $category) {
                    ForEach(categories, id: \.self) { cat in
                        Text(cat).tag(cat)
                    }
                }

                VStack(alignment: .leading, spacing: 6) {
                    Text("Icon")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    LazyVGrid(columns: Array(repeating: GridItem(.fixed(32), spacing: 6), count: 8), spacing: 6) {
                        ForEach(symbolOptions, id: \.self) { sym in
                            Button {
                                symbolName = sym
                            } label: {
                                Image(systemName: sym)
                                    .frame(width: 28, height: 28)
                                    .background(symbolName == sym ? Color.accentColor.opacity(0.22) : Color.secondary.opacity(0.08))
                                    .foregroundStyle(symbolName == sym ? Color.accentColor : .primary)
                                    .clipShape(RoundedRectangle(cornerRadius: 6))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }

                Toggle("Enable version checks for this tool", isOn: $isEnabled)
                Toggle("Defer major version updates", isOn: $ignoreMajorUpdates)
            }

            Section("Installed Version Detection (Local)") {
                HStack {
                    TextField("Version command (e.g. node -v, go version)", text: $localCommand)
                    Button(isTestingLocal ? "..." : "Test") {
                        Task { await testLocalCommand() }
                    }
                    .disabled(localCommand.trimmingCharacters(in: .whitespaces).isEmpty || isTestingLocal)
                }

                TextField("Optional Version Regex (leave blank for auto-detection)", text: $localVersionRegex)

                if !localTestOutput.isEmpty {
                    Text(localTestOutput)
                        .font(.system(.caption, design: .monospaced))
                        .foregroundStyle(.secondary)
                        .textSelection(.enabled)
                }
            }

            Section("Latest Version Source (Online)") {
                Picker("Source", selection: $sourceKind) {
                    ForEach(VersionSourceKind.allCases) { kind in
                        Text(kind.displayName).tag(kind)
                    }
                }

                if sourceKind.requiresParam {
                    HStack {
                        TextField(sourceKind.paramLabel, text: $sourceParam)
                        Button(isTestingLatest ? "..." : "Test") {
                            Task { await testLatestVersion() }
                        }
                        .disabled(isTestingLatest)
                    }
                } else {
                    HStack {
                        Text("No additional parameter required.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Spacer()
                        Button(isTestingLatest ? "..." : "Test Source") {
                            Task { await testLatestVersion() }
                        }
                        .disabled(isTestingLatest)
                    }
                }

                if sourceKind.supportsSecondaryParam {
                    TextField("JSON Key Path (e.g. tag_name or 0.latest)", text: $sourceSecondaryParam)
                } else if sourceKind == .shellCommand {
                    TextField("Optional Regex (leave blank for auto)", text: $sourceSecondaryParam)
                }

                if !latestTestOutput.isEmpty {
                    Text(latestTestOutput)
                        .font(.system(.caption, design: .monospaced))
                        .foregroundStyle(.secondary)
                        .textSelection(.enabled)
                }
            }

            Section("Update / Uninstall Commands & Reference") {
                TextField("Update command (e.g. brew upgrade git, or 'auto')", text: $updateCommand)
                TextField("Uninstall command (optional, leave blank for auto)", text: $uninstallCommand)
                TextField("Release Notes URL (optional)", text: $releaseNotesURL)
            }
        }
        .formStyle(.grouped)
    }

    private var footer: some View {
        HStack {
            Button("Cancel") {
                dismiss()
            }
            .keyboardShortcut(.cancelAction)

            Spacer()

            if selectedTab == 1 || isEditing {
                Button(isEditing ? "Save Changes" : "Add Tool") {
                    saveCustomTool()
                }
                .buttonStyle(.borderedProminent)
                .disabled(!canSaveCustom)
                .keyboardShortcut(.defaultAction)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
    }

    private var isEditing: Bool {
        if case .edit = mode { return true }
        return false
    }

    private var canSaveCustom: Bool {
        !name.trimmingCharacters(in: .whitespaces).isEmpty &&
        !localCommand.trimmingCharacters(in: .whitespaces).isEmpty &&
        (!sourceKind.requiresParam || !sourceParam.trimmingCharacters(in: .whitespaces).isEmpty)
    }

    private func buildToolItem() -> ToolItem {
        let existingID: UUID = {
            if case .edit(let tool) = mode { return tool.id }
            return UUID()
        }()

        return ToolItem(
            id: existingID,
            name: name.trimmingCharacters(in: .whitespacesAndNewlines),
            symbolName: symbolName,
            category: category,
            localCommand: localCommand.trimmingCharacters(in: .whitespacesAndNewlines),
            localVersionRegex: localVersionRegex.trimmingCharacters(in: .whitespacesAndNewlines),
            sourceKind: sourceKind,
            sourceParam: sourceParam.trimmingCharacters(in: .whitespacesAndNewlines),
            sourceSecondaryParam: sourceSecondaryParam.trimmingCharacters(in: .whitespacesAndNewlines),
            updateCommand: updateCommand.trimmingCharacters(in: .whitespacesAndNewlines),
            uninstallCommand: uninstallCommand.trimmingCharacters(in: .whitespacesAndNewlines),
            releaseNotesURL: releaseNotesURL.trimmingCharacters(in: .whitespacesAndNewlines),
            isEnabled: isEnabled,
            skippedVersion: skippedVersion,
            ignoreMajorUpdates: ignoreMajorUpdates
        )
    }

    private func saveCustomTool() {
        onSave(buildToolItem())
        dismiss()
    }

    private func testLocalCommand() async {
        isTestingLocal = true
        defer { isTestingLocal = false }

        let res = await ShellExecutor.shared.run(localCommand, timeout: 10)
        if res.exitCode == 0,
           let parsed = SemVer.extractVersion(from: res.combinedOutput, customPattern: localVersionRegex) {
            localTestOutput = "Detected: \(parsed) (raw: \(res.combinedOutput))"
        } else {
            localTestOutput = "Failed (\(res.exitCode)): \(res.combinedOutput)"
        }
    }

    private func testLatestVersion() async {
        isTestingLatest = true
        defer { isTestingLatest = false }

        let draft = buildToolItem()
        do {
            let latest = try await VersionFetcher.shared.fetchLatestVersion(for: draft)
            latestTestOutput = "Latest version: \(latest)"
        } catch {
            latestTestOutput = "Error: \(error.localizedDescription)"
        }
    }
}
