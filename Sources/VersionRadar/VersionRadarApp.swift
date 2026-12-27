import AppKit
import SwiftUI

@main
struct VersionRadarApp: App {
    @State private var store = ToolStore()
    @State private var pendingEditorMode: ToolEditorSheet.Mode?
    @Environment(\.openWindow) private var openWindow

    init() {
        // Trigger initial background version check on startup
        let initialStore = _store.wrappedValue
        Task { @MainActor in
            await initialStore.checkAll(notifyIfFound: false)
            await initialStore.runFirstLaunchDetectionIfNeeded()
        }
    }

    var body: some Scene {
        MenuBarExtra {
            MenuBarPopoverView(store: store) { requestedMode in
                pendingEditorMode = requestedMode
                openWindow(id: "main")
                NSApp.activate(ignoringOtherApps: true)
            }
        } label: {
            menuBarLabel
        }
        .menuBarExtraStyle(.window)

        Window("VersionRadar", id: "main") {
            MainWindowView(store: store, pendingEditorMode: $pendingEditorMode)
        }
        .defaultSize(width: 920, height: 600)
    }

    @ViewBuilder
    private var menuBarLabel: some View {
        HStack(spacing: 4) {
            if store.securityAlertCount > 0 {
                Image(systemName: "exclamationmark.shield.fill")
                Text("\(store.securityAlertCount)")
                    .font(.caption2.bold())
            } else {
                Image(systemName: store.updateAvailableCount > 0 ? "arrow.down.circle.fill" : "arrow.triangle.2.circlepath.circle")
                if store.updateAvailableCount > 0 {
                    Text("\(store.updateAvailableCount)")
                        .font(.caption2.bold())
                }
            }
        }
    }
}
