import Foundation
import UserNotifications

/// Posts a "Awake is On/Off" notification. Each one clears the last, so Notification Center
/// holds at most one Awake entry.
@MainActor
final class Notifier: NSObject, UNUserNotificationCenterDelegate {
    private let center = UNUserNotificationCenter.current()
    private var pending: Task<Void, Never>?

    override init() {
        super.init()
        center.delegate = self
    }

    /// Queues behind any earlier post, so rapid toggles arrive in order.
    func post(isActive: Bool) {
        let previous = pending
        pending = Task { [center] in
            await previous?.value
            // The first call shows the permission prompt; later calls return the saved answer.
            guard (try? await center.requestAuthorization(options: [.alert])) == true else { return }

            let content = UNMutableNotificationContent()
            content.title = isActive ? "Wide awake" : "Drifting off"
            content.body = isActive
                ? "Your Mac won't doze off until you say so."
                : "Your Mac can sleep whenever it's ready."
            // A fresh identifier each time: reusing one makes macOS update the delivered
            // notification silently, with no banner.
            center.removeAllDeliveredNotifications()
            let request = UNNotificationRequest(identifier: UUID().uuidString, content: content, trigger: nil)
            try? await center.add(request)
        }
    }

    /// Waits until every queued notification has been handed to the system.
    func flush() async {
        await pending?.value
    }

    // Show banners even if macOS considers Awake the active app.
    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter,
                                            willPresent notification: UNNotification,
                                            withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        completionHandler([.banner, .list])
    }
}
