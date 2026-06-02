import SwiftUI

/// Main tab shell — iOS 26 floating glass tab bar.
struct MainTabView: View {
    @EnvironmentObject var authStore: AuthStore
    @State private var wsManager = WebSocketManager.shared
    @State private var selectedTab: Tab = .camera

    var body: some View {
        TabView(selection: $selectedTab) {
            Tab("Camera", systemImage: "camera.fill", value: Tab.camera) {
                NavigationStack { CameraView().navigationBarHidden(true) }
            }

            Tab("Chats", systemImage: "bubble.left.and.bubble.right.fill", value: Tab.chats) {
                NavigationStack { ConversationsListView() }
            }

            Tab("Profile", systemImage: "person.circle.fill", value: Tab.profile) {
                NavigationStack { ProfileView() }
            }
        }
        .tint(Color.snapYellow)
        // iOS 26: floating glass tab bar that hides on scroll
        .tabBarMinimizeBehavior(.onScrollDown)
        .task {
            HapticEngine.shared.prepare()
            if let token = try? await JWTManager.shared.retrieveAccessToken() {
                await wsManager.connect(token: token)
            }
        }
    }

    enum Tab: Hashable { case camera, chats, profile }
}

struct ConversationsListView: View {
    @State private var conversations: [ConversationItem] = []
    @Namespace private var zoomNamespace

    var body: some View {
        ZStack {
            Color.snapDark.ignoresSafeArea()

            if conversations.isEmpty {
                emptyState
            } else {
                List(conversations) { conv in
                    NavigationLink(value: conv) {
                        ConversationRowView(conversation: conv)
                    }
                    .listRowBackground(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .fill(.ultraThinMaterial)
                            .padding(.vertical, 2)
                    )
                    .listRowSeparator(.hidden)
                }
                .scrollContentBackground(.hidden)
                .navigationDestination(for: ConversationItem.self) { conv in
                    ConversationThreadView(
                        viewModel: ConversationThreadViewModel(
                            conversationID: conv.id,
                            participantName: conv.participantName,
                            participantID: conv.participantID
                        )
                    )
                    // iOS 18+: zoom transition from list row to full thread
                    .navigationTransition(.zoom(sourceID: conv.id, in: zoomNamespace))
                }
            }
        }
        .navigationTitle("Chats")
        .navigationBarTitleDisplayMode(.large)
        .toolbarColorScheme(.dark, for: .navigationBar)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button { } label: {
                    Image(systemName: "square.and.pencil")
                        .foregroundStyle(Color.snapYellow)
                }
            }
        }
    }

    private var emptyState: some View {
        VStack(spacing: 16) {
            Image(systemName: "camera.fill")
                .font(.system(size: 56))
                .foregroundStyle(Color.snapYellow.opacity(0.5))
                .symbolEffect(.breathe)
            Text("No snaps yet")
                .font(.title3.bold())
                .foregroundStyle(.white.opacity(0.7))
            Text("Find a friend to start snapping")
                .font(.subheadline)
                .foregroundStyle(.white.opacity(0.4))
        }
    }
}

struct ConversationItem: Identifiable, Hashable {
    let id: String
    let participantName: String
    let participantID: String
    let lastMessageAt: Date?
}

struct ConversationRowView: View {
    let conversation: ConversationItem

    var body: some View {
        HStack(spacing: 14) {
            AvatarView(name: conversation.participantName, size: 50)

            VStack(alignment: .leading, spacing: 3) {
                Text(conversation.participantName)
                    .font(.headline)
                    .foregroundStyle(.white)
                if let date = conversation.lastMessageAt {
                    Text(date.formatted(.relative(presentation: .named)))
                        .font(.caption)
                        .foregroundStyle(.white.opacity(0.45))
                }
            }

            Spacer()
            Image(systemName: "chevron.right")
                .font(.caption.bold())
                .foregroundStyle(.white.opacity(0.25))
        }
        .padding(.vertical, 6)
    }
}

struct AvatarView: View {
    let name: String
    let size: CGFloat

    var body: some View {
        ZStack {
            Circle()
                .fill(Color.snapYellow.opacity(0.18))
                .frame(width: size, height: size)
                // iOS 26 Liquid Glass on avatar ring
                .overlay(
                    Circle()
                        .strokeBorder(Color.snapYellow.opacity(0.4), lineWidth: 1.5)
                )
            Text(name.prefix(1).uppercased())
                .font(.system(size: size * 0.4, weight: .bold, design: .rounded))
                .foregroundStyle(Color.snapYellow)
        }
    }
}
