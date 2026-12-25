import BrushKit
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

    /// The sessions that wore this head, the oldest first.
    private let used: [Bristle]
    private let sessionsLeft: Int
    private let timeText: String?

    init(head: BrushHead, sessions: [StoredSession]) {
        let own = sessions.filter { $0.head?.chipID == head.chipID }.reversed()
        // Two-minute bristles stand for the use that no session of this head explains: a session that the handle no
        // longer keeps or stored without a head, and the extra wear of too much pressure.
        let unexplained = head.useSeconds - own.reduce(0) { $0 + $1.duration }
        used = Array(
            repeating: Bristle(duration: BrushHead.sessionSeconds, hadTooMuchPressure: false),
            count: max(0, unexplained / BrushHead.sessionSeconds)
        ) + own.map { Bristle(duration: $0.duration, hadTooMuchPressure: ($0.pressureSeconds ?? 0) > 0) }
        sessionsLeft = head.sessionsLeft
        timeText = head.timeLeft(after: sessions).flatMap { DateComponentsFormatter.localizedString(from: $0, unitsStyle: .full) }
    }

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
                if let timeText {
                    Text("≈ \(timeText)")
                        .font(.footnote.weight(.semibold))
                        .padding(.top, 4)
                }
            }
            .foregroundStyle(isWornOutSoon ? .warning : .ink)
            // Large text shrinks before it touches the bristles.
            .lineLimit(1)
            .minimumScaleFactor(0.4)
            .padding(54)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Brush head")
        .accessibilityValue(spokenValue)
    }

    private var spokenValue: Text {
        let counts = Text(
            "\(sessionsLeft) sessions left, \(used.count) used, \(used.count(where: \.hadTooMuchPressure)) with too much pressure"
        )
        return timeText.map { Text("\(counts), enough for about \($0)") } ?? counts
    }
}

#Preview("New, used, worn") {
    VStack {
        ForEach([0, 68, 154], id: \.self) { count in
            let demo = DemoBrush(sessionCount: count)
            if let head = demo.reading.head { BristleRing(head: head, sessions: demo.sessions) }
        }
    }
    .padding()
    .background(.page)
}
