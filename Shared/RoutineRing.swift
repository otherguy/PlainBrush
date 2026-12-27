import BrushKit
import SwiftUI

/// The timer of a brushing, with one arc for each part of the mouth.
struct RoutineRing: View {
    let reading: HandleReading
    var lineWidth: CGFloat = 14

    @Environment(\.isLuminanceReduced) private var isLuminanceReduced
    @Environment(\.locale) private var locale
    @Environment(\.dynamicTypeSize) private var typeSize

    private var isTooHigh: Bool { reading.pressure?.isTooHigh == true }

    var body: some View {
        let elapsed = reading.elapsed ?? 0, length = max(reading.length ?? BrushHead.sessionSeconds, 1)
        VStack(spacing: 14) {
            ZStack {
                ForEach(0 ..< reading.segmentCount, id: \.self) { index in
                    let progress = min(max(Double(elapsed * reading.segmentCount) / Double(length) - Double(index), 0), 1)
                    PartArc(index: index, count: reading.segmentCount, lineWidth: lineWidth, progress: 1)
                        .foregroundStyle(.used.opacity(0.3))
                    PartArc(index: index, count: reading.segmentCount, lineWidth: lineWidth, progress: progress)
                        .foregroundStyle(isTooHigh ? .pressure : .fresh)
                        // The color must not fade like the digits, because it changes together with the text below the ring.
                        .animation(nil, value: isTooHigh)
                }
                VStack(spacing: 0) {
                    Text(Duration.seconds(elapsed), format: .time(pattern: .minuteSecond))
                        .font(.system(.largeTitle, design: .rounded, weight: .semibold))
                        .monospacedDigit()
                        .accessibilityLabel(Duration.seconds(elapsed).spoken)
                    if let segment = reading.segment {
                        part(segment)
                            .font(.footnote)
                            .foregroundStyle(.secondaryInk)
                            .accessibilityElement(children: .ignore)
                            .accessibilityLabel("Part \(segment) of \(reading.segmentCount)")
                    }
                }
                .lineLimit(1)
                .minimumScaleFactor(0.4)
                .padding(lineWidth * (typeSize.isAccessibilitySize ? 1.8 : 2.8))
            }
            .aspectRatio(1, contentMode: .fit)
            // The arc moves and the digits fade for the whole second.
            .animation(isLuminanceReduced ? nil : .linear(duration: 1), value: elapsed)
            ZStack {
                // Always the space of both texts. Another width or height moves the ring, and its digits follow a second later.
                pressureLabel(isTooHigh: false).hidden()
                pressureLabel(isTooHigh: true).hidden()
                // The first value comes after the start of the motor. Some models have no pressure sensor or only send a value when the
                // pressure is too high.
                if reading.pressure != nil { pressureLabel(isTooHigh: isTooHigh) }
            }
        }
        .foregroundStyle(.ink)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.updatesFrequently)
        // Someone who cannot see the ring hears when to go to the next part, and when to press less.
        .onChange(of: reading.segment) { old, segment in
            guard old != nil, let segment else { return }
            LocalizedStringResource("Part \(segment) of \(reading.segmentCount)").announce(in: locale)
        }
        .task(id: isTooHigh) {
            // A shorter press is over before VoiceOver speaks.
            guard isTooHigh, await (try? Task.sleep(for: .seconds(0.5))) != nil else { return }
            LocalizedStringResource("Press less").announce(in: locale)
        }
    }

    private func pressureLabel(isTooHigh: Bool) -> some View {
        Label(
            isTooHigh ? "Press less" : "Pressure is good",
            systemImage: isTooHigh ? "exclamationmark.triangle.fill" : "checkmark.circle.fill"
        )
        .font(.headline)
        .foregroundStyle(isTooHigh ? .warning : .fresh)
    }

    /// The ring of the watch has no space for the words in large text.
    @ViewBuilder private func part(_ segment: Int) -> some View {
        let words = Text("Part \(segment) of \(reading.segmentCount)")
        if typeSize.isAccessibilitySize {
            ViewThatFits(in: .horizontal) {
                words
                Text(verbatim: "\(segment)/\(reading.segmentCount)")
            }
        } else {
            words
        }
    }
}

/// The arc of one part of the ring. The gap to the next arc is the same at each size of the ring.
@Animatable
private struct PartArc: Shape {
    @AnimatableIgnored let index: Int
    @AnimatableIgnored let count: Int
    @AnimatableIgnored let lineWidth: CGFloat
    /// From 0 to 1.
    var progress: Double

    func path(in rect: CGRect) -> Path {
        let radius = (min(rect.width, rect.height) - lineWidth) / 2
        guard progress > 0, radius > 0 else { return Path() }
        // Each round end reaches half a line width into the gap.
        let gap = (lineWidth + 3) / radius, part = 2 * Double.pi / Double(count)
        let arc = Path { path in
            path.addRelativeArc(
                center: CGPoint(x: rect.midX, y: rect.midY), radius: radius,
                startAngle: .radians(Double(index) * part + gap / 2 - .pi / 2), delta: .radians((part - gap) * progress)
            )
        }
        return arc.strokedPath(StrokeStyle(lineWidth: lineWidth, lineCap: .round))
    }
}

#Preview("Good, too high") {
    VStack(spacing: 40) {
        RoutineRing(reading: DemoBrush(elapsed: 47).reading)
        RoutineRing(reading: DemoBrush(elapsed: 95, hasTooMuchPressure: true).reading)
    }
    .padding(60)
    .background(.page)
}
