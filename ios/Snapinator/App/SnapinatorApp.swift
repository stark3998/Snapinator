import SwiftUI

@main
struct SnapinatorApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) var appDelegate
    // @Observable classes use @State, not @StateObject
    @State private var authStore = AuthStore()
    @State private var wsManager = WebSocketManager.shared
    @State private var notificationHandler = NotificationHandler()

    var body: some Scene {
        WindowGroup {
            RootCoordinatorView()
                .environment(authStore)
                .environment(wsManager)
                .environment(notificationHandler)
                .onAppear {
                    notificationHandler.setup()
                }
        }
    }
}
