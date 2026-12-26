import SwiftUI

struct AutoDetectSheet: View {
    @Bindable var store: ToolStore
    var previewResults: [DetectedTool]? = nil
    @Environment(\.dismiss) private var dismiss

    @State private var isScanning = true
    @State private var results: [DetectedTool] = []
    @State private var selected: Set<String> = []
    @State private var searchText = ""

    var body: some View {
        VStack(spacing: 0) {
            header
            Divider()
            Group {
                if isScanning {
                    scanningView
                } else if results.isEmpty {
                    emptyView
                } else {
                    resultsList
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            Divider()
            footer
        }
        .frame(width: 620, height: 580)
        .task { await scan() }
    }

    // MARK: - Sections

    private var header: some View {
        HStack(spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(Theme.brandGradient)
                Image(systemName: "wand.and.stars")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(.white)
            }
            .frame(width: 36, height: 36)

            VStack(alignment: .leading, spacing: 2) {
                Text("Auto-Detect Tools")
                    .font(.system(size: 15, weight: .bold))
                Text(headerSubtitle)
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
            }

            Spacer()

            if !isScanning && !results.isEmpty {
                HStack(spacing: 6) {
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(.secondary)
                    TextField("Filter…", text: $searchText)
                        .textFieldStyle(.plain)
                        .font(.system(size: 12))
                }
                .padding(.horizontal, 9)
                .frame(width: 170, height: 28)
                .background(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(Color.primary.opacity(0.07))
                )
            }
        }
        .padding(16)
    }

    private var headerSubtitle: String {
        if isScanning { return "Scanning PATH, Homebrew, and global npm packages…" }
        if results.isEmpty { return "No new tools found" }
        return "Found \(results.count) \(results.count == 1 ? "tool" : "tools") not yet in your list"
    }

    private var scanningView: some View {
        VStack(spacing: 12) {
            ProgressView()
                .controlSize(.large)
            Text("Scanning installed tools…")
                .font(.system(size: 13, weight: .medium))
            Text("This usually takes just a few seconds.")
                .font(.system(size: 11.5))
                .foregroundStyle(.secondary)
        }
    }

    private var emptyView: some View {
        VStack(spacing: 10) {
            Image(systemName: "checkmark.seal.fill")
                .font(.system(size: 34))
                .foregroundStyle(Theme.ok)
            Text("All detected tools are already tracked")
                .font(.system(size: 13, weight: .semibold))
            Text("You can still add custom tools manually using the + button.")
                .font(.system(size: 11.5))
                .foregroundStyle(.secondary)
        }
    }

    private var resultsList: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 18) {
                ForEach(DetectGroup.allCases) { group in
                    let items = filtered(group)
                    if !items.isEmpty {
                        section(group, items: items)
                    }
                }
            }
            .padding(16)
        }
    }

    private func section(_ group: DetectGroup, items: [DetectedTool]) -> some View {
        let ids = Set(items.map(\.id))
        let allSelected = ids.isSubset(of: selected)

        return VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Image(systemName: group.symbol)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(Theme.info)
                Text(group.title)
                    .font(.system(size: 12.5, weight: .semibold))
                Text("\(items.count)")
                    .font(.system(size: 10, weight: .bold))
                    .monospacedDigit()
                    .padding(.horizontal, 5)
                    .padding(.vertical, 1)
                    .background(Capsule().fill(Color.primary.opacity(0.08)))
                    .foregroundStyle(.secondary)
                Spacer()
                Button(allSelected ? "Clear" : "Select all") {
                    if allSelected {
                        selected.subtract(ids)
                    } else {
                        selected.formUnion(ids)
                    }
                }
                .buttonStyle(.plain)
                .font(.system(size: 11.5, weight: .medium))
                .foregroundStyle(Theme.info)
            }

            Text(group.subtitle)
                .font(.system(size: 11))
                .foregroundStyle(.secondary)

            VStack(spacing: 4) {
                ForEach(items) { item in
                    row(item)
                }
            }
        }
    }

    private func row(_ item: DetectedTool) -> some View {
        let isSelected = selected.contains(item.id)

        return Button {
            if isSelected {
                selected.remove(item.id)
            } else {
                selected.insert(item.id)
            }
        } label: {
            HStack(spacing: 10) {
                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 16))
                    .foregroundStyle(isSelected ? Theme.info : Color.secondary)

                ToolIconBadge(symbol: item.tool.symbolName, color: Theme.info, size: 26)

                VStack(alignment: .leading, spacing: 1) {
                    Text(item.tool.name)
                        .font(.system(size: 12.5, weight: .semibold))
                        .lineLimit(1)
                    Text(item.location ?? item.tool.localCommand)
                        .font(.system(size: 10.5, design: .monospaced))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                }

                Spacer(minLength: 8)

                if let version = item.version {
                    Text(version)
                        .font(.system(size: 11, design: .monospaced))
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2)
                        .background(Capsule().fill(Color.primary.opacity(0.07)))
                        .foregroundStyle(.secondary)
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
            .background(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(isSelected ? Theme.info.opacity(0.10) : Color.primary.opacity(0.04))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .strokeBorder(isSelected ? Theme.info.opacity(0.35) : Color.primary.opacity(0.05), lineWidth: 1)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private var footer: some View {
        HStack {
            Button {
                Task { await scan() }
            } label: {
                Label("Rescan", systemImage: "arrow.clockwise")
            }
            .disabled(isScanning)

            Spacer()

            Button("Cancel") { dismiss() }
                .keyboardShortcut(.cancelAction)

            Button(selected.isEmpty ? "Add Tools" : "Add \(selected.count) \(selected.count == 1 ? "Tool" : "Tools")") {
                let picked = results.filter { selected.contains($0.id) }.map(\.tool)
                store.addTools(picked)
                dismiss()
            }
            .buttonStyle(.borderedProminent)
            .tint(Theme.info)
            .disabled(selected.isEmpty || isScanning)
            .keyboardShortcut(.defaultAction)
        }
        .padding(16)
    }

    // MARK: - Logic

    private func filtered(_ group: DetectGroup) -> [DetectedTool] {
        results.filter { item in
            item.group == group &&
            (searchText.isEmpty || item.tool.name.localizedCaseInsensitiveContains(searchText))
        }
    }

    private func scan() async {
        if let previewResults {
            results = previewResults
            selected = Set(previewResults.filter { $0.group.defaultSelected }.map(\.id))
            isScanning = false
            return
        }
        isScanning = true
        let found = await ToolDetector.shared.detect(existing: store.tools)
        results = found
        selected = Set(found.filter { $0.group.defaultSelected }.map(\.id))
        isScanning = false
    }
}
