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
    @State private var editableCommandDraft = ""
    @State private var copiedFeedback = false

    enum WindowFilter: String, CaseIterable, Identifiable {
        case all = "Semua"
        case updates = "Perlu Update"
        case upToDate = "Terbaru"
        case missing = "Tidak Terpasang"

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
                    Label("Deteksi Otomatis", systemImage: "wand.and.stars")
                }
                .help("Pindai tool yang terpasang di Mac ini")

                Button {
                    Task { await store.checkAll(notifyIfFound: false) }
                } label: {
                    if store.isCheckingAll {
                        ProgressView().controlSize(.small)
                    } else {
                        Label("Cek Semua", systemImage: "arrow.clockwise")
                    }
                }
                .disabled(store.isCheckingAll)

                Button {
                    editorMode = .add
                } label: {
                    Label("Tambah Tool", systemImage: "plus")
                }

                Button {
                    showSettingsSheet = true
                } label: {
                    Label("Pengaturan", systemImage: "gearshape")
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
        .onAppear {
            consumePendingAutoDetect()
        }
        .onChange(of: store.pendingAutoDetect) { _, _ in
            consumePendingAutoDetect()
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
                    TextField("Cari nama atau kategori...", text: $searchText)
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

            List(filteredTools, selection: $selectedToolID) { tool in
                let st = store.state(for: tool)
                HStack(spacing: 10) {
                    Image(systemName: tool.symbolName)
                        .foregroundStyle(statusColor(st.status))
                        .frame(width: 22)

                    VStack(alignment: .leading, spacing: 2) {
                        HStack {
                            Text(tool.name)
                                .font(.body.weight(.medium))
                                .opacity(tool.isEnabled ? 1 : 0.5)
                            if !tool.isEnabled {
                                Text("Nonaktif")
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                            }
                        }

                        Text(sidebarSubtitle(for: tool, state: st))
                            .font(.caption)
                            .foregroundStyle(st.status == .updateAvailable ? Theme.update : Color.secondary)
                            .lineLimit(1)
                    }

                    Spacer()

                    if st.status == .checking || st.isUpdating {
                        ProgressView().controlSize(.small)
                    } else if st.status == .updateAvailable {
                        Circle()
                            .fill(Theme.update)
                            .frame(width: 8, height: 8)
                    }
                }
                .padding(.vertical, 3)
                .tag(tool.id)
            }
            .listStyle(.sidebar)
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
                "Pilih Tool",
                systemImage: "arrow.triangle.2.circlepath.circle",
                description: Text("Pilih salah satu tool di sebelah kiri untuk melihat detail versi, perintah update, dan log.")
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
                    Label("Cek", systemImage: "arrow.clockwise")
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
            }
        }
    }

    private func versionCards(tool: ToolItem, state: ToolRuntimeState) -> some View {
        HStack(spacing: 12) {
            versionCard(
                title: "Versi Terpasang",
                value: state.installedVersion ?? (state.status == .checking ? "Memeriksa..." : "Tidak ditemukan"),
                accent: state.installedVersion == nil ? .secondary : .primary
            )

            versionCard(
                title: "Versi Terbaru",
                value: state.latestVersion ?? (state.status == .checking ? "Memeriksa..." : "-"),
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

    private func environmentDetails(tool: ToolItem, state: ToolRuntimeState) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Informasi Lokal")
                .font(.headline)

            Grid(alignment: .leading, horizontalSpacing: 14, verticalSpacing: 6) {
                GridRow {
                    Text("Perintah Lokal").foregroundStyle(.secondary)
                    Text(tool.localCommand).font(.system(.body, design: .monospaced)).textSelection(.enabled)
                }
                GridRow {
                    Text("Lokasi Binary").foregroundStyle(.secondary)
                    Text(state.binaryPath ?? "Tidak ditemukan di PATH").font(.system(.body, design: .monospaced)).textSelection(.enabled)
                }
                GridRow {
                    Text("Sumber Instalasi").foregroundStyle(.secondary)
                    Text(state.installSourceHint ?? "-").font(.body)
                }
                if let checked = state.lastCheckedAt {
                    GridRow {
                        Text("Terakhir Dicek").foregroundStyle(.secondary)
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
                Text("Perintah Update")
                    .font(.headline)
                Spacer()
                if state.suggestedUpdateCommand != editableCommandDraft && !state.suggestedUpdateCommand.isEmpty {
                    Button("Reset Saran") {
                        editableCommandDraft = state.suggestedUpdateCommand
                    }
                    .buttonStyle(.plain)
                    .font(.caption)
                    .foregroundStyle(Color.accentColor)
                }
            }

            HStack(spacing: 8) {
                TextField("Masukkan perintah update...", text: $editableCommandDraft)
                    .textFieldStyle(.roundedBorder)
                    .font(.system(.body, design: .monospaced))

                Button {
                    store.copyToClipboard(effectiveCmd)
                    copiedFeedback = true
                    DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                        copiedFeedback = false
                    }
                } label: {
                    Label(copiedFeedback ? "Tersalin" : "Salin", systemImage: copiedFeedback ? "checkmark" : "doc.on.doc")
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
                        Label("Update Sekarang", systemImage: "arrow.down.circle.fill")
                    }
                }
                .buttonStyle(.borderedProminent)
                .tint(state.status == .updateAvailable ? Theme.update : Theme.info)
                .disabled(effectiveCmd.isEmpty || state.isUpdating)
            }

            Text("Tips: Perintah dijalankan melalui zsh dengan PATH lengkap (/opt/homebrew, ~/.local/bin, nvm, pyenv, dll).")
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
                Text("Log Eksekusi Update")
                    .font(.headline)
                Spacer()
                if let ok = state.lastUpdateSucceeded {
                    Label(ok ? "Berhasil" : "Gagal", systemImage: ok ? "checkmark.circle.fill" : "xmark.octagon.fill")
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
            HStack {
                Text("Pengaturan VersionRadar")
                    .font(.headline)
                Spacer()
                Button("Selesai") { showSettingsSheet = false }
                    .keyboardShortcut(.defaultAction)
            }
            .padding(16)

            Divider()

            Form {
                Section("Pengecekan Otomatis") {
                    Picker("Interval Cek Latar Belakang", selection: $store.checkIntervalMinutes) {
                        Text("Manual saja").tag(0)
                        Text("Setiap 1 jam").tag(60)
                        Text("Setiap 6 jam").tag(360)
                        Text("Setiap 24 jam").tag(1440)
                    }

                    Toggle("Notifikasi macOS saat ada update baru", isOn: $store.notificationsEnabled)
                }

                Section("Data Tool") {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Reset ke Daftar Default")
                            Text("Mengembalikan preset Node.js, npm, Python, pip, Homebrew, dan Git.")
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

    private func consumePendingEditor() {
        if let pending = pendingEditorMode {
            editorMode = pending
            pendingEditorMode = nil
        }
    }

    private func sidebarSubtitle(for tool: ToolItem, state: ToolRuntimeState) -> String {
        switch state.status {
        case .checking: return "Memeriksa..."
        case .updateAvailable: return "\(state.installedVersion ?? "?") → \(state.latestVersion ?? "?")"
        case .upToDate: return "\(state.installedVersion ?? "?") (Terbaru)"
        case .notInstalled: return "Tidak terpasang"
        case .error(let msg): return "Error: \(msg)"
        case .idle: return tool.localCommand
        }
    }

    private func statusLabel(_ status: ToolCheckStatus) -> String {
        switch status {
        case .idle: return "Siap"
        case .checking: return "Memeriksa..."
        case .upToDate: return "Terbaru"
        case .updateAvailable: return "Update Tersedia"
        case .notInstalled: return "Tidak Terpasang"
        case .error: return "Gagal Cek"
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
