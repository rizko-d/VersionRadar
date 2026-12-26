import Foundation
import UserNotifications

@MainActor
final class NotificationManager {
    static let shared = NotificationManager()

    private var isBundleAvailable: Bool {
        Bundle.main.bundleIdentifier != nil && Bundle.main.bundleURL.pathExtension == "app"
    }

    private init() {}

    func requestPermissionIfNeeded() {
        guard isBundleAvailable else { return }
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge]) { _, _ in }
    }

    func notifyUpdatesAvailable(toolNames: [String]) {
        guard isBundleAvailable, !toolNames.isEmpty else { return }
        let content = UNMutableNotificationContent()
        let count = toolNames.count
        content.title = "VersionRadar: \(count) \(count == 1 ? "update" : "updates") available"
        content.body = toolNames.prefix(5).joined(separator: ", ") + (count > 5 ? ", ..." : "")
        content.sound = .default

        let request = UNNotificationRequest(
            identifier: "version-radar-updates-\(Int(Date().timeIntervalSince1970))",
            content: content,
            trigger: nil
        )
        UNUserNotificationCenter.current().add(request)
    }
}
