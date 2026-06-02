import ActivityKit
import Foundation
import SwiftUI

/// Live Activity / Dynamic Island for snap send progress.
/// Add this file to both the main app target AND a SnapinatorWidgetExtension target.
struct SnapDeliveryAttributes: ActivityAttributes {
    public struct ContentState: Codable, Hashable {
        var progress: Double    // 0...1
        var recipientName: String
        var status: DeliveryStatus
    }

    let snapID: String

    enum DeliveryStatus: String, Codable, Hashable {
        case encrypting = "Encrypting"
        case uploading  = "Sending"
        case delivered  = "Delivered"
        case failed     = "Failed"
    }
}

// MARK: - Widget Extension Views (add to SnapinatorWidget target)

// Dynamic Island compact view
// struct SnapDeliveryLiveActivity: Widget {
//     var body: some WidgetConfiguration {
//         ActivityConfiguration(for: SnapDeliveryAttributes.self) { context in
//             // Lock screen / banner
//             SnapDeliveryBannerView(context: context)
//         } dynamicIsland: { context in
//             DynamicIsland {
//                 DynamicIslandExpandedRegion(.leading) {
//                     Image(systemName: "camera.fill")
//                         .foregroundStyle(Color.snapYellow)
//                 }
//                 DynamicIslandExpandedRegion(.center) {
//                     Text(context.state.status.rawValue)
//                         .font(.caption.bold())
//                         .foregroundStyle(.white)
//                 }
//                 DynamicIslandExpandedRegion(.trailing) {
//                     ProgressView(value: context.state.progress)
//                         .tint(Color.snapYellow)
//                         .frame(width: 40)
//                 }
//             } compactLeading: {
//                 Image(systemName: "camera.fill")
//                     .foregroundStyle(Color.snapYellow)
//                     .font(.caption)
//             } compactTrailing: {
//                 ProgressView(value: context.state.progress)
//                     .tint(Color.snapYellow)
//                     .frame(width: 28)
//             } minimal: {
//                 Image(systemName: "camera.fill")
//                     .foregroundStyle(Color.snapYellow)
//                     .font(.caption2)
//             }
//         }
//     }
// }

// MARK: - Main App Integration

@MainActor
final class SnapDeliveryActivityManager {
    private var activity: Activity<SnapDeliveryAttributes>?

    func start(snapID: String, recipientName: String) {
        guard ActivityAuthorizationInfo().areActivitiesEnabled else { return }
        let attributes = SnapDeliveryAttributes(snapID: snapID)
        let state = SnapDeliveryAttributes.ContentState(
            progress: 0,
            recipientName: recipientName,
            status: .encrypting
        )
        activity = try? Activity.request(
            attributes: attributes,
            content: .init(state: state, staleDate: nil),
            pushType: nil
        )
    }

    func update(progress: Double, status: SnapDeliveryAttributes.DeliveryStatus, recipientName: String) async {
        let state = SnapDeliveryAttributes.ContentState(
            progress: progress,
            recipientName: recipientName,
            status: status
        )
        await activity?.update(.init(state: state, staleDate: nil))
    }

    func end(recipientName: String) async {
        let state = SnapDeliveryAttributes.ContentState(
            progress: 1,
            recipientName: recipientName,
            status: .delivered
        )
        await activity?.end(.init(state: state, staleDate: nil), dismissalPolicy: .after(.now + 3))
        activity = nil
    }
}
