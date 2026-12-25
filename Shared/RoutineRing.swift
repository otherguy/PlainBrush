import BrushKit
import SwiftUI

/// The timer of a brushing, with one arc for each part of the mouth.
struct RoutineRing: View {
    let reading: HandleReading
    var lineWidth: CGFloat = 14

    @Environment(\.isLuminanceReduced) private var isLuminanceReduced

    private var isTooHigh: Bool { reading.pressure?.isTooHigh == true }

    var body: some View {
        let elapsed = reading.elapsed ?? 0, target = max(reading.target ?? BrushHead.sessionSeconds, 1)
        VStack(spacing: 14) {
            ZStack {
                ForEach(0 ..< reading.segmentCount, id: \.self) { index in
                    let part = 1 / Double(reading.segmentCount), start = Double(index) * part
                    let progress = min(max(Double(elapsed) / Double(target) - start, 0), part) / part
                    PartArc(index: index, count: reading.segmentCount, lineWidth: lineWidth, progress: 1)
                        .foregroundStyle(.used.opacity(0.3))
                    PartArc(index: index, count: reading.segmentCount, lineWidth: lineWidth, progress: progress)
                        .foregroundStyle(isTooHigh ? .pressure : .fresh)
                }
                VStack(spacing: 0) {
                    Text(Duration.seconds(elapsed), format: .time(pattern: .minuteSecond))
                        .font(.system(.largeTitle, design: .rounded, weight: .semibold))
                        .monospacedDigit()
                    if let segment = reading.segment {
                        Text("Part \(segment) of \(reading.segmentCount)")
                            .font(.footnote)
                            .foregroundStyle(.secondaryInk)
                    }
                }
                .lineLimit(1)
                .minimumScaleFactor(0.4)
                .padding(lineWidth * 2.8)
            }
            .aspectRatio(1, contentMode: .fit)
            .animation(isLuminanceReduced ? nil : .linear(duration: 1), value: elapsed)
            // Some models have no pressure sensor.
            if reading.pressure != nil {
                Label(
                    isTooHigh ? "Press less" : "Pressure is good",
                    systemImage: isTooHigh ? "exclamationmark.triangle.fill" : "checkmark.circle.fill"
                )
                .font(.headline)
                .foregroundStyle(isTooHigh ? .warning : .fresh)
            }
        }
        .foregroundStyle(.ink)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.updatesFrequently)
    }
}

/// The arc of one part of the ring. The gap to the next arc is the same at each size of the ring.
private struct PartArc: Shape {
    let index: Int
    let count: Int
    let lineWidth: CGFloat
    /// From 0 to 1.
    var progress: Double

    var animatableData: Double {
        get { progress }
        set { progress = newValue }
    }

    func path(in rect: CGRect) -> Path {
        let radius = (min(rect.width, rect.height) - lineWidth) / 2
        guard progress > 0, radius > 0 else { return Path() }
        // Each round end reaches half a line width into the gap.
        let gap = (lineWidth + 3) / radius, part = 2 * Double.pi / Double(count)
        let start = Double(index) * part + gap / 2 - .pi / 2
        let arc = Path { path in
            path.addArc(
                center: CGPoint(x: rect.midX, y: rect.midY), radius: radius,
                startAngle: .radians(start), endAngle: .radians(start + (part - gap) * progress), clockwise: false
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
