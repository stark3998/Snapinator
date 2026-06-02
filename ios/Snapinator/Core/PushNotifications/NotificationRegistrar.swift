import Foundation
import UserNotifications

final class NotificationRegistrar {
    static let shared = NotificationRegistrar()

    func requestAuthorization() async -> Bool {
        let center = UNUserNotificationCenter.current()
        return (try? await center.requestAuthorization(options: [.alert, .badge, .sound])) ?? false
    }

    func register(deviceToken: Data) {
        let tokenString = deviceToken.map { String(format: "%02.2hhx", $0) }.joined()
        Task {
            do {
                var request = URLRequest(url: Configuration.apiBaseURL.appendingPathComponent("/notifications/register"))
                request.httpMethod = "POST"
                request.setValue("application/json", forHTTPHeaderField: "Content-Type")
                let body: [String: Any] = ["platform": "apns", "device_token": tokenString]
                request.httpBody = try JSONSerialization.data(withJSONObject: body)
                try await NetworkClient.shared.performVoid(request)
            } catch {
                print("[APNs] Token registration failed: \(error)")
            }
        }
    }
}
