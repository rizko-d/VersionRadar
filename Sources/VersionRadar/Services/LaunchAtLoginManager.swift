import Foundation
import ServiceManagement

@MainActor
final class LaunchAtLoginManager {
    static let shared = LaunchAtLoginManager()

    private init() {}

    var isSupportedBundle: Bool {
        Bundle.main.bundleIdentifier != nil && Bundle.main.bundleURL.pathExtension == "app"
    }

    var isEnabled: Bool {
        guard isSupportedBundle else { return false }
        return SMAppService.mainApp.status == .enabled
    }

    var requiresApproval: Bool {
        guard isSupportedBundle else { return false }
        return SMAppService.mainApp.status == .requiresApproval
    }

    var statusNote: String {
        guard isSupportedBundle else {
            return "Available when running from the packaged .app bundle."
        }
        switch SMAppService.mainApp.status {
        case .enabled:
            return "VersionRadar will start automatically when you sign in to macOS."
        case .requiresApproval:
            return "Approve VersionRadar in System Settings → General → Login Items."
        case .notRegistered:
            return "Start VersionRadar automatically on macOS login."
        case .notFound:
            return "Tip: Copy VersionRadar.app to /Applications for reliable Login Item registration."
        @unknown default:
            return ""
        }
    }

    @discardableResult
    func setEnabled(_ enabled: Bool) -> String? {
        guard isSupportedBundle else {
            return "Launch at Login requires running from VersionRadar.app."
        }
        do {
            if enabled {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
            return nil
        } catch {
            return error.localizedDescription
        }
    }
}
