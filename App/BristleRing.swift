import BrushKit
import SwiftUI

/// One bristle for each session of a brush head. Used bristles are grey and bent.
struct BristleRing: View {
    /// From this number of sessions on, the ring shows that the head wears out soon.
    static let lastSessions = 30

    let sessionsLeft: Int
    let sessionLimit: Int

    private var isWornOutSoon: Bool { sessionsLeft <= Self.lastSessions }

    var body: some View {
        Canvas { context, size in
            let radius = min(size.width, size.height) / 2
            let center = CGPoint(x: size.width / 2, y: size.height / 2)
            func point(_ angle: Double, _ distance: Double) -> CGPoint {
                CGPoint(x: center.x + sin(angle) * distance * radius, y: center.y - cos(angle) * distance * radius)
            }
            for index in 0 ..< sessionLimit {
                let angle = 2 * Double.pi * Double(index) / Double(sessionLimit)
                let isUsed = index < sessionLimit - sessionsLeft
                // A repeatable scatter, so that a bristle keeps its shape between two frames.
                let scatter = sin(Double(index) * 12.9898) * 43758.5453
                let bend = isUsed ? (scatter - scatter.rounded(.down)) * 2 - 1 : 0
                var bristle = Path()
                bristle.move(to: point(angle, 0.73))
                bristle.addQuadCurve(to: point(angle + bend * 0.09, 0.93 + bend * 0.06), control: point(angle, 0.86))
                context.stroke(
                    bristle, with: .color(isUsed ? .used : isWornOutSoon ? .warning : .fresh),
                    style: StrokeStyle(lineWidth: radius * 0.018, lineCap: .round)
                )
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
        .accessibilityValue("\(sessionsLeft) of \(sessionLimit) sessions left")
    }
}

#Preview("New, used, worn") {
    VStack {
        BristleRing(sessionsLeft: 180, sessionLimit: 180)
        BristleRing(sessionsLeft: 112, sessionLimit: 180)
        BristleRing(sessionsLeft: 24, sessionLimit: 180)
    }
    .padding()
    .background(.page)
}
