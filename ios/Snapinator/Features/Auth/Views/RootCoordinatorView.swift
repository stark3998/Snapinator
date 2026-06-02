import SwiftUI

struct RootCoordinatorView: View {
    @Environment(AuthStore.self) var authStore

    var body: some View {
        Group {
            switch authStore.state {
            case .loading:
                SplashView()
            case .unauthenticated:
                AuthFlowView()
            case .authenticated:
                MainTabView()
            }
        }
        .animation(.easeInOut(duration: 0.3), value: authStore.state)
    }
}
