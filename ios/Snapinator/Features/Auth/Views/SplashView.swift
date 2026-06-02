import SwiftUI

struct SplashView: View {
    @State private var phase: Float = 0

    var body: some View {
        ZStack {
            // iOS 18+ MeshGradient — animated living background
            TimelineView(.animation(minimumInterval: 1 / 30)) { timeline in
                let t = Float(timeline.date.timeIntervalSinceReferenceDate)
                MeshGradient(
                    width: 3,
                    height: 3,
                    points: [
                        [0.0, 0.0], [0.5, 0.0], [1.0, 0.0],
                        [0.0, 0.5 + 0.05 * sin(t * 0.8)],
                        [0.5 + 0.08 * cos(t * 0.6), 0.5 + 0.06 * sin(t * 1.1)],
                        [1.0, 0.5 + 0.05 * cos(t * 0.9)],
                        [0.0, 1.0], [0.5, 1.0], [1.0, 1.0],
                    ],
                    colors: [
                        .black, Color(hex: "#111111"), .black,
                        Color(hex: "#1A1400"), Color(hex: "#332900"), Color(hex: "#1A1400"),
                        .black, Color(hex: "#0D0B00"), .black,
                    ]
                )
                .ignoresSafeArea()
            }

            VStack(spacing: 16) {
                Image(systemName: "camera.fill")
                    .font(.system(size: 72))
                    .foregroundStyle(Color.snapYellow)
                    .symbolEffect(.breathe)

                Text("Snapinator")
                    .font(.system(size: 36, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
            }
        }
    }
}
