import SwiftUI

/// A session that wore the brush head.
struct Bristle: Equatable {
    /// Seconds of brushing.
    let duration: Int
    let hadTooMuchPressure: Bool
}

/// One bristle for each session of a brush head. A bristle that is still fresh is straight and stands for two minutes.
/// A used bristle is bent, as long as its session, and has another colour when the pressure sensor triggered.
struct BristleRing: View {
    /// From this number of sessions on, the ring shows that the head wears out soon.
    static let lastSessions = 30
    /// The longest routine of a handle in seconds. It fills the ring up to its edge.
    private nonisolated static let longestSession = 180

    /// The oldest session first.
    let used: [Bristle]
    let sessionsLeft: Int

    private var isWornOutSoon: Bool { sessionsLeft <= Self.lastSessions }

    var body: some View {
        Canvas { context, size in
            let radius = min(size.width, size.height) / 2
            let center = CGPoint(x: size.width / 2, y: size.height / 2)
            func point(_ angle: Double, _ distance: Double) -> CGPoint {
                CGPoint(x: center.x + sin(angle) * distance * radius, y: center.y - cos(angle) * distance * radius)
            }
            func draw(_ index: Int, seconds: Int, bend: Double, color: Color) {
                let angle = 2 * Double.pi * Double(index) / Double(used.count + sessionsLeft)
                let length = 0.26 * Double(min(seconds, Self.longestSession)) / Double(Self.longestSession)
                var path = Path()
                path.move(to: point(angle, 0.72))
                path.addQuadCurve(to: point(angle + bend * 0.05, 0.72 + length), control: point(angle, 0.72 + length * 0.6))
                context.stroke(path, with: .color(color), style: StrokeStyle(lineWidth: radius * 0.018, lineCap: .round))
            }
            for (index, bristle) in used.enumerated() {
                // A repeatable scatter, so that a bristle keeps its shape between two frames.
                let scatter = sin(Double(index) * 12.9898) * 43758.5453
                draw(
                    index, seconds: bristle.duration, bend: (scatter - scatter.rounded(.down)) * 2 - 1,
                    color: bristle.hadTooMuchPressure ? .pressure : .used
                )
            }
            for index in 0 ..< sessionsLeft {
                draw(used.count + index, seconds: 120, bend: 0, color: isWornOutSoon ? .warning : .fresh)
            }
        }
        .aspectRatio(1, contentMode: .fit)
        .overlay {
            VStack(spacing: 0) {
                Text(sessionsLeft, format: .number)
                    .font(.system(.largeTitle, design: .rounded, weight: .semibold))
                    .monospacedDigit()
                    .contentTransition(.numericText(value: Double(sessionsLeft)))
                Text("sessions left")
                    .font(.footnote)
                    .foregroundStyle(.secondaryInk)
            }
            .foregroundStyle(isWornOutSoon ? .warning : .ink)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Brush head")
        .accessibilityValue(
            "\(sessionsLeft) sessions left, \(used.count) used, \(used.count(where: \.hadTooMuchPressure)) with too much pressure"
        )
    }
}

extension [Bristle] {
    /// Sessions for previews and the demo brush.
    static func sample(_ count: Int) -> [Bristle] {
        (0 ..< count).map { index in
            Bristle(duration: [120, 118, 180, 121, 64, 120, 176, 95, 120, 133, 180, 120, 31][index % 13], hadTooMuchPressure: index % 5 == 2)
        }
    }
}

#Preview("New, used, worn") {
    VStack {
        BristleRing(used: [], sessionsLeft: 180)
        BristleRing(used: .sample(68), sessionsLeft: 112)
        BristleRing(used: .sample(156), sessionsLeft: 24)
    }
    .padding()
    .background(.page)
}
