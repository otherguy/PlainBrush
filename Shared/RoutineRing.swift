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
                    let length = part - 0.024
                    arc(from: start + 0.012, length: length).foregroundStyle(.used.opacity(0.3))
                    arc(from: start + 0.012, length: length * progress).foregroundStyle(isTooHigh ? .pressure : .fresh)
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

    private func arc(from start: Double, length: Double) -> some View {
        Circle()
            .trim(from: start, to: start + length)
            .stroke(style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
            .rotationEffect(.degrees(-90))
            .padding(lineWidth / 2)
            .opacity(length > 0 ? 1 : 0)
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
