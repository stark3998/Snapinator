import SwiftUI

struct ProfileView: View {
    @Environment(AuthStore.self) var authStore

    var body: some View {
        ZStack {
            Color.snapDark.ignoresSafeArea()

            VStack(spacing: 24) {
                Circle()
                    .fill(Color.snapYellow.opacity(0.2))
                    .frame(width: 96, height: 96)
                    .overlay(
                        Image(systemName: "person.fill")
                            .font(.system(size: 48))
                            .foregroundStyle(Color.snapYellow)
                    )

                Text("Your Profile")
                    .font(.title2.bold())
                    .foregroundStyle(.white)

                Spacer()

                SnapButton(title: "Sign Out", icon: "rectangle.portrait.and.arrow.right", style: .ghost) {
                    await authStore.signOut()
                }
                .padding(.horizontal, 32)
                .padding(.bottom, 40)
            }
            .padding(.top, 48)
        }
        .navigationTitle("Profile")
        .navigationBarTitleDisplayMode(.inline)
        .toolbarColorScheme(.dark, for: .navigationBar)
    }
}
