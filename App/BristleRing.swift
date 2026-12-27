import BrushKit
import SwiftUI

/// A session that wore the brush head.
struct Bristle: Equatable {
    /// Seconds of brushing.
    let duration: Int
    let hadTooMuchPressure: Bool
}

private extension Path {
    static func circle(at center: CGPoint, radius: Double) -> Path {
        Path(ellipseIn: CGRect(x: center.x - radius, y: center.y - radius, width: 2 * radius, height: 2 * radius))
    }
}

/// One bristle for each session of a brush head. A bristle that is still fresh is straight and stands for two minutes.
/// A used bristle is bent, as long as its session, and has another colour when the pressure sensor triggered. With Differentiate
/// Without Color, that one also has a dot at its tip.
struct BristleRing: View {
    /// The longest routine of a handle in seconds. It fills the ring up to its edge.
    private nonisolated static let longestSession = 180

    /// The sessions that wore this head, the oldest first.
    private let used: [Bristle]
    private let sessionsLeft: Int
    private let isWornOutSoon: Bool
    private let timeLeft: DateComponents?
    @Environment(\.locale) private var locale
    @Environment(\.accessibilityDifferentiateWithoutColor) private var differentiatesWithoutColor
    @Environment(\.dynamicTypeSize) private var typeSize

    init(head: BrushHead, sessions: [StoredSession]) {
        let own = head.sessions(outOf: sessions).reversed()
        // Two-minute bristles stand for the use that no session of this head explains: a session that the handle no
        // longer keeps or stored without a head, and the extra wear of too much pressure.
        let unexplained = head.useSeconds - own.reduce(0) { $0 + $1.duration }
        used = Array(
            repeating: Bristle(duration: BrushHead.sessionSeconds, hadTooMuchPressure: false),
            count: max(0, unexplained / BrushHead.sessionSeconds)
        ) + own.map { Bristle(duration: $0.duration, hadTooMuchPressure: $0.hadTooMuchPressure) }
        sessionsLeft = head.sessionsLeft
        isWornOutSoon = head.isWornOutSoon
        timeLeft = head.timeLeft(after: sessions)
    }

    var body: some View {
        Canvas { context, size in
            let radius = min(size.width, size.height) / 2
            let center = CGPoint(x: size.width / 2, y: size.height / 2)
            func point(_ angle: Double, _ distance: Double) -> CGPoint {
                CGPoint(x: center.x + sin(angle) * distance * radius, y: center.y - cos(angle) * distance * radius)
            }
            var dots = Path()
            func draw(_ index: Int, seconds: Int, bend: Double, color: Color, hasDot: Bool = false) {
                let angle = 2 * Double.pi * Double(index) / Double(used.count + sessionsLeft)
                let length = 0.26 * Double(min(seconds, Self.longestSession)) / Double(Self.longestSession)
                var path = Path()
                path.move(to: point(angle, 0.72))
                let tip = point(angle + bend * 0.05, 0.72 + length)
                path.addQuadCurve(to: tip, control: point(angle, 0.72 + length * 0.6))
                context.stroke(path, with: .color(color), style: StrokeStyle(lineWidth: radius * 0.018, lineCap: .round))
                if hasDot { dots.addPath(.circle(at: tip, radius: radius * 0.028)) }
            }
            for (index, bristle) in used.enumerated() {
                // A repeatable scatter, so that a bristle keeps its shape between two frames.
                let scatter = sin(Double(index) * 12.9898) * 43758.5453
                draw(
                    index, seconds: bristle.duration, bend: (scatter - scatter.rounded(.down)) * 2 - 1,
                    color: bristle.hadTooMuchPressure ? .pressure : .used,
                    hasDot: bristle.hadTooMuchPressure && differentiatesWithoutColor
                )
            }
            for index in 0 ..< sessionsLeft {
                draw(used.count + index, seconds: 120, bend: 0, color: isWornOutSoon ? .warning : .fresh)
            }
            // Above all bristles, so that none covers a dot.
            context.fill(dots, with: .color(.pressure))
        }
        .aspectRatio(1, contentMode: .fit)
        .overlay {
            VStack(spacing: 0) {
                Text(sessionsLeft, format: .number)
                    .font(.system(.largeTitle, design: .rounded, weight: .semibold))
                    .monospacedDigit()
                    .contentTransition(.numericText(value: Double(sessionsLeft)))
                // The number is the text above.
                Text(LocalizedStringResource("sessions left (caption)", defaultValue: "\(sessionsLeft) sessions left"))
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
            .dynamicTypeSize(...DynamicTypeSize.accessibility3)
            .lineLimit(1)
            .minimumScaleFactor(0.4)
            // With the largest text, the ring is as wide as the page.
            .padding(typeSize.isAccessibilitySize ? 68 : 54)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Brush head")
        .accessibilityValue(spokenValue)
    }

    private var timeText: String? {
        let formatter = DateComponentsFormatter()
        formatter.unitsStyle = .full
        formatter.calendar?.locale = locale
        return timeLeft.flatMap(formatter.string)
    }

    private var spokenValue: Text {
        let counts = Text(
            "\(sessionsLeft) sessions left, \(used.count) used, \(used.count(where: \.hadTooMuchPressure)) with excessive pressure"
        )
        return timeText.map { Text("\(counts), enough for about \($0)") } ?? counts
    }
}

/// The ring of a handle that tells nothing about its head: the holes of the bristles in a grey band.
struct EmptyRing: View {
    enum Reason { case noHead, noReminder }

    /// Nil when the handle has not said yet which head it has.
    let reason: Reason?

    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var showsHelp = false

    var body: some View {
        Canvas { context, size in
            let radius = min(size.width, size.height) / 2, center = CGPoint(x: size.width / 2, y: size.height / 2)
            context.stroke(.circle(at: center, radius: radius * 0.81), with: .color(.used.opacity(0.18)), lineWidth: radius * 0.18)
            for (row, distance) in [0.76, 0.81, 0.86].enumerated() {
                for index in 0 ..< 48 {
                    let angle = 2 * Double.pi * (Double(index) + (row == 1 ? 0.5 : 0)) / 48
                    let hole = CGPoint(x: center.x + sin(angle) * distance * radius, y: center.y - cos(angle) * distance * radius)
                    context.fill(.circle(at: hole, radius: radius * 0.011), with: .color(.used.opacity(0.45)))
                }
            }
        }
        .aspectRatio(1, contentMode: .fit)
        .accessibilityHidden(true)
        .overlay {
            if let reason {
                VStack(spacing: 0) {
                    Text(reason == .noHead ? "No brush head attached" : "The brush does not count the use of its head")
                        .font(.system(.headline, design: .rounded))
                        .multilineTextAlignment(.center)
                        .minimumScaleFactor(0.5)
                        .foregroundStyle(.secondaryInk)
                    helpButton(for: reason)
                }
                .padding(46)
            }
        }
    }

    private func helpButton(for reason: Reason) -> some View {
        Button { showsHelp = true } label: {
            Label("Help with the brush head", systemImage: "info.circle")
                .labelStyle(.iconOnly)
                .font(.title3)
                .frame(width: 44, height: 44)
                .contentShape(.rect)
        }
        .foregroundStyle(.fresh)
        // With the arrow at its top, the popover does not cover the text of the ring.
        .popover(isPresented: $showsHelp, arrowEdge: .top) {
            ScrollView {
                // The handle can miss a head that is on, and it does not tell this from a removed head.
                Text(reason == .noHead
                    ? "If a head is on, take it off, wait a few seconds and push it on again. The brush cannot detect a head without a chip."
                    : "This brush counts the use of its head only while its reminder for a new head is on. You can start the reminder in the app of the brand.")
                    .font(.subheadline)
                    .foregroundStyle(.ink)
                    .frame(idealWidth: 280, maxWidth: .infinity, alignment: .leading)
                    .padding()
            }
            .scrollBounceBehavior(.basedOnSize)
            .presentationDetents([.medium, .large])
            // A popover cuts off the largest texts.
            .presentationCompactAdaptation(typeSize.isAccessibilitySize ? .sheet : .popover)
        }
    }
}

#Preview("No head") { EmptyRing(reason: .noHead).padding(80).background(.page) }
#Preview("No reminder") { EmptyRing(reason: .noReminder).padding(80).background(.page) }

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
