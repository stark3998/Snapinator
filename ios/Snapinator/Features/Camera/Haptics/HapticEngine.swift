import CoreHaptics
import UIKit

/// Reusable CoreHaptics engine. All patterns pre-compiled at startup for zero latency on first play.
@MainActor
final class HapticEngine {
    static let shared = HapticEngine()

    private var engine: CHHapticEngine?
    private var shutterPlayer: CHHapticPatternPlayer?
    private var snapReceivedPlayer: CHHapticPatternPlayer?
    private var messageSentPlayer: CHHapticPatternPlayer?
    private var filterTickPlayer: CHHapticPatternPlayer?

    func prepare() {
        guard CHHapticEngine.capabilitiesForHardware().supportsHaptics else { return }
        do {
            engine = try CHHapticEngine()
            engine?.playsHapticsOnly = true
            engine?.isAutoShutdownEnabled = true
            engine?.resetHandler = { [weak self] in
                Task { @MainActor in self?.prepare() }
            }
            try engine?.start()
            try compilePatterns()
        } catch {
            print("[Haptics] Setup failed: \(error)")
        }
    }

    // MARK: - Play

    func playShutter() { try? shutterPlayer?.start(atTime: CHHapticTimeImmediate) }
    func playSnapReceived() { try? snapReceivedPlayer?.start(atTime: CHHapticTimeImmediate) }
    func playMessageSent() { try? messageSentPlayer?.start(atTime: CHHapticTimeImmediate) }
    func playFilterTick() { try? filterTickPlayer?.start(atTime: CHHapticTimeImmediate) }

    // Also expose UIFeedbackGenerator shortcut for places that don't need custom patterns
    func impact(_ style: UIImpactFeedbackGenerator.FeedbackStyle) {
        UIImpactFeedbackGenerator(style: style).impactOccurred()
    }

    // MARK: - Compile patterns once

    private func compilePatterns() throws {
        guard let engine else { return }

        // Shutter: sharp transient + subtle rumble — like a real camera
        let shutterPattern = try CHHapticPattern(events: [
            CHHapticEvent(
                eventType: .hapticTransient,
                parameters: [
                    CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.95),
                    CHHapticEventParameter(parameterID: .hapticIntensity, value: 1.0),
                ],
                relativeTime: 0
            ),
            CHHapticEvent(
                eventType: .hapticContinuous,
                parameters: [
                    CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.1),
                    CHHapticEventParameter(parameterID: .hapticIntensity, value: 0.3),
                ],
                relativeTime: 0.05,
                duration: 0.15
            ),
        ], parameters: [])
        shutterPlayer = try engine.makePlayer(with: shutterPattern)

        // Snap received: gentle double-tap (like a notification knock)
        let snapReceivedPattern = try CHHapticPattern(events: [
            CHHapticEvent(
                eventType: .hapticTransient,
                parameters: [
                    CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.5),
                    CHHapticEventParameter(parameterID: .hapticIntensity, value: 0.6),
                ],
                relativeTime: 0
            ),
            CHHapticEvent(
                eventType: .hapticTransient,
                parameters: [
                    CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.4),
                    CHHapticEventParameter(parameterID: .hapticIntensity, value: 0.4),
                ],
                relativeTime: 0.1
            ),
        ], parameters: [])
        snapReceivedPlayer = try engine.makePlayer(with: snapReceivedPattern)

        // Message sent: soft upward whoosh fade
        let sentPattern = try CHHapticPattern(events: [
            CHHapticEvent(
                eventType: .hapticContinuous,
                parameters: [
                    CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.2),
                    CHHapticEventParameter(parameterID: .hapticIntensity, value: 0.5),
                ],
                relativeTime: 0,
                duration: 0.12
            ),
        ], parameters: [
            CHHapticParameter(
                parameterID: .hapticIntensityControl,
                curve: CHHapticParameterCurve(
                    parameterID: .hapticIntensityControl,
                    controlPoints: [
                        CHHapticParameterCurve.ControlPoint(relativeTime: 0, value: 0.5),
                        CHHapticParameterCurve.ControlPoint(relativeTime: 0.12, value: 0.0),
                    ],
                    relativeTime: 0
                )
            ),
        ])
        messageSentPlayer = try engine.makePlayer(with: sentPattern)

        // Filter tick: ultra-light click (like a mechanical detent)
        let tickPattern = try CHHapticPattern(events: [
            CHHapticEvent(
                eventType: .hapticTransient,
                parameters: [
                    CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.8),
                    CHHapticEventParameter(parameterID: .hapticIntensity, value: 0.25),
                ],
                relativeTime: 0
            ),
        ], parameters: [])
        filterTickPlayer = try engine.makePlayer(with: tickPattern)
    }
}
