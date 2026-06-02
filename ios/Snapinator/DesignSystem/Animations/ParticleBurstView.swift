import SwiftUI

/// Snap-yellow particle burst — plays once when a message is successfully sent.
struct ParticleBurstView: View {
    let origin: CGPoint
    @State private var particles: [Particle] = []
    @State private var playing = false

    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 60, paused: !playing)) { timeline in
            Canvas { context, _ in
                let now = timeline.date.timeIntervalSinceReferenceDate
                for particle in particles {
                    let age = now - particle.birthTime
                    guard age < particle.lifetime else { continue }
                    let progress = age / particle.lifetime
                    let x = particle.origin.x + cos(particle.angle) * particle.speed * age * 60
                    let y = particle.origin.y + sin(particle.angle) * particle.speed * age * 60
                        + 0.5 * 200 * age * age  // gravity
                    let opacity = 1.0 - progress
                    let radius = particle.radius * (1 - 0.5 * progress)
                    context.fill(
                        Path(ellipseIn: CGRect(x: x - radius, y: y - radius, width: radius * 2, height: radius * 2)),
                        with: .color(Color.snapYellow.opacity(opacity))
                    )
                }
            }
        }
        .allowsHitTesting(false)
        .onChange(of: playing) { _, _ in }
    }

    func burst() {
        let now = Date.timeIntervalSinceReferenceDate
        particles = (0..<16).map { _ in
            Particle(
                origin: origin,
                angle: Double.random(in: -Double.pi...Double.pi),
                speed: Double.random(in: 1.5...4.0),
                radius: Double.random(in: 3...7),
                lifetime: Double.random(in: 0.5...0.9),
                birthTime: now
            )
        }
        playing = true
        Task {
            try? await Task.sleep(for: .seconds(1))
            playing = false
            particles = []
        }
    }
}

private struct Particle {
    let origin: CGPoint
    let angle: Double
    let speed: Double
    let radius: Double
    let lifetime: Double
    let birthTime: TimeInterval
}
