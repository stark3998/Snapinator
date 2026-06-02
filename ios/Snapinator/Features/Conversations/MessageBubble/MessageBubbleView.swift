import SwiftUI

struct MessageBubbleView: View {
    let message: LocalMessage
    let isOutgoing: Bool

    var body: some View {
        HStack(alignment: .bottom, spacing: 0) {
            if isOutgoing { Spacer(minLength: 56) }

            VStack(alignment: isOutgoing ? .trailing : .leading, spacing: 3) {
                bubbleContent
                    .id(message.id)
                statusRow
            }

            if !isOutgoing { Spacer(minLength: 56) }
        }
    }

    @ViewBuilder
    private var bubbleContent: some View {
        switch message.content {
        case .text(let text):
            Text(text)
                .padding(.horizontal, 14)
                .padding(.vertical, 9)
                .background(
                    isOutgoing
                        ? AnyShapeStyle(Color.snapYellow.opacity(0.9))
                        : AnyShapeStyle(.ultraThinMaterial)   // iOS 26 glass for incoming
                )
                .foregroundStyle(isOutgoing ? Color.snapDark : .white)
                .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .cornerRadii(
                        topLeading: 20, topTrailing: 20,
                        bottomLeading: isOutgoing ? 20 : 4,
                        bottomTrailing: isOutgoing ? 4 : 20,
                        style: .continuous
                    )
                )
                .font(.body)

        case .snap(let snapID):
            SnapThumbnailView(snapID: snapID)
                .frame(width: 200, height: 200)
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                // Apply Polaroid reveal when snap first appears
                .polaroidReveal()
                .onAppear {
                    HapticEngine.shared.playSnapReceived()
                }
        }
    }

    @ViewBuilder
    private var statusRow: some View {
        if isOutgoing {
            HStack(spacing: 4) {
                Text(message.timestamp.formatted(.relative(presentation: .named)))
                    .font(.caption2)
                    .foregroundStyle(.white.opacity(0.4))

                Group {
                    switch message.status {
                    case .sending:
                        ProgressView().scaleEffect(0.45).tint(.white.opacity(0.5))
                    case .sent:
                        Image(systemName: "checkmark")
                            .foregroundStyle(.white.opacity(0.5))
                    case .delivered:
                        Image(systemName: "checkmark.circle.fill")
                            .foregroundStyle(Color.snapYellow)
                    case .failed:
                        Image(systemName: "exclamationmark.circle.fill")
                            .foregroundStyle(.red)
                    }
                }
                .font(.caption2)
                .animation(.spring(response: 0.3), value: message.status)
            }
        }
    }
}

struct SnapThumbnailView: View {
    let snapID: String

    var body: some View {
        ZStack {
            // iOS 26 glass surface
            Rectangle()
                .fill(.ultraThinMaterial)

            VStack(spacing: 10) {
                Image(systemName: "camera.fill")
                    .font(.system(size: 36))
                    .foregroundStyle(Color.snapYellow)
                    .symbolEffect(.breathe)
                Text("Tap to reveal")
                    .font(.caption.bold())
                    .foregroundStyle(.white.opacity(0.8))
            }
        }
    }
}
