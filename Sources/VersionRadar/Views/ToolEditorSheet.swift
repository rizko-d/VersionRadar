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
    @State private var releaseNotesURL: String = ""
    @State private var isEnabled: Bool = true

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
            _releaseNotesURL = State(initialValue: tool.releaseNotesURL)
            _isEnabled = State(initialValue: tool.isEnabled)
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            header

            Divider()

            if case .add = mode {
                Picker("", selection: $selectedTab) {
                    Text("Katalog Preset").tag(0)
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
            Text(isEditing ? "Edit Tool" : "Tambah Tool Baru")
                .font(.headline)
            Spacer()
            if case .edit(let tool) = mode, let onDelete {
                Button(role: .destructive) {
                    onDelete(tool)
                    dismiss()
                } label: {
                    Label("Hapus", systemImage: "trash")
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
                            Label("Sudah ada", systemImage: "checkmark.circle.fill")
                                .font(.caption)
                                .foregroundStyle(.green)
                        } else {
                            Button("Tambah") {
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
            Section("Identitas") {
                TextField("Nama Tool (mis. Bun, TypeScript, FFmpeg)", text: $name)

                Picker("Kategori", selection: $category) {
                    ForEach(categories, id: \.self) { cat in
                        Text(cat).tag(cat)
                    }
                }

                VStack(alignment: .leading, spacing: 6) {
                    Text("Ikon")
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

                Toggle("Aktifkan pengecekan tool ini", isOn: $isEnabled)
            }

            Section("Deteksi Versi Terpasang (Lokal)") {
                HStack {
                    TextField("Perintah cek versi (mis. node -v, go version)", text: $localCommand)
                    Button(isTestingLocal ? "..." : "Test") {
                        Task { await testLocalCommand() }
                    }
                    .disabled(localCommand.trimmingCharacters(in: .whitespaces).isEmpty || isTestingLocal)
                }

                TextField("Regex Versi Opsional (kosongkan = deteksi otomatis)", text: $localVersionRegex)

                if !localTestOutput.isEmpty {
                    Text(localTestOutput)
                        .font(.system(.caption, design: .monospaced))
                        .foregroundStyle(.secondary)
                        .textSelection(.enabled)
                }
            }

            Section("Sumber Versi Terbaru (Online)") {
                Picker("Sumber", selection: $sourceKind) {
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
                        Text("Tidak memerlukan parameter tambahan.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Spacer()
                        Button(isTestingLatest ? "..." : "Test Sumber") {
                            Task { await testLatestVersion() }
                        }
                        .disabled(isTestingLatest)
                    }
                }

                if sourceKind.supportsSecondaryParam {
                    TextField("JSON Key Path (mis. tag_name atau 0.latest)", text: $sourceSecondaryParam)
                } else if sourceKind == .shellCommand {
                    TextField("Regex Opsional (kosongkan = otomatis)", text: $sourceSecondaryParam)
                }

                if !latestTestOutput.isEmpty {
                    Text(latestTestOutput)
                        .font(.system(.caption, design: .monospaced))
                        .foregroundStyle(.secondary)
                        .textSelection(.enabled)
                }
            }

            Section("Perintah Update & Referensi") {
                TextField("Perintah update (mis. brew upgrade git, atau 'auto')", text: $updateCommand)
                TextField("URL Release Notes (opsional)", text: $releaseNotesURL)
            }
        }
        .formStyle(.grouped)
    }

    private var footer: some View {
        HStack {
            Button("Batal") {
                dismiss()
            }
            .keyboardShortcut(.cancelAction)

            Spacer()

            if selectedTab == 1 || isEditing {
                Button(isEditing ? "Simpan Perubahan" : "Tambah Tool") {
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
            releaseNotesURL: releaseNotesURL.trimmingCharacters(in: .whitespacesAndNewlines),
            isEnabled: isEnabled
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
            localTestOutput = "Terdeteksi: \(parsed) (raw: \(res.combinedOutput))"
        } else {
            localTestOutput = "Gagal (\(res.exitCode)): \(res.combinedOutput)"
        }
    }

    private func testLatestVersion() async {
        isTestingLatest = true
        defer { isTestingLatest = false }

        let draft = buildToolItem()
        do {
            let latest = try await VersionFetcher.shared.fetchLatestVersion(for: draft)
            latestTestOutput = "Versi terbaru: \(latest)"
        } catch {
            latestTestOutput = "Error: \(error.localizedDescription)"
        }
    }
}
