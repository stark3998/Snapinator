import Foundation
import Observation
import UserNotifications

@MainActor
@Observable
final class NotificationHandler: NSObject, UNUserNotificationCenterDelegate {
    var pendingConversationID: String?

    func setup() {
        UNUserNotificationCenter.current().delegate = self
    }

    // App is in foreground
    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        let userInfo = notification.request.content.userInfo
        if userInfo["type"] as? String == "snap_received" {
            completionHandler([])  // suppress banner — WS delivers it
        } else {
            completionHandler([.banner, .sound])
        }
    }

    // User tapped notification (background / cold start)
    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping () -> Void
    ) {
        let userInfo = response.notification.request.content.userInfo
        if let convID = userInfo["conversation_id"] as? String {
            pendingConversationID = convID
        }
        completionHandler()
    }

    static func handleBackground(userInfo: [AnyHashable: Any]) async {
        // Pre-download snap ciphertext if content-available notification
        guard let convID = userInfo["conversation_id"] as? String,
              let snapID = userInfo["snap_id"] as? String else { return }
        _ = convID; _ = snapID
        // Trigger prefetch via SnapAPI
    }
}
