import BrushKit
import SwiftUI

/// The battery, the settings and the last session of a handle.
struct HandleValues: View {
    let reading: HandleReading
    var lastSession: StoredSession?
    /// For a page without the bristle ring.
    var showsHead = false
    /// For a screen with space for larger symbols and wider gaps.
    var isLarge = false

    @ScaledMetric private var scale = 1.0

    var body: some View {
        VStack(alignment: .leading, spacing: isLarge ? 16 : 10) {
            if let battery = reading.battery {
                // The symbols exist in steps of 25 %, but with a bolt only for the full battery.
                let step = Int((Double(battery) / 25).rounded()) * 25
                let isCharging = reading.state == .charging
                // This symbol is wide and filled, so it looks as large as the others in a smaller size.
                row(
                    "Battery", battery.percent { isCharging ? Text("\($0), \(Text("charging"))") : $0 },
                    symbol: isCharging ? "battery.100percent.bolt" : "battery.\(step)percent", largeFont: .title2,
                    isWarning: battery < 20 && !isCharging
                )
            }
            if let mode = reading.mode {
                let name = Text(mode.name).inEnglish
                row("Mode", reading.intensity.map { Text("\(name), \(Text($0.name))") } ?? name, symbol: "dial.medium")
            }
            if showsHead, let head = reading.head {
                row("Brush head", Text("\(head.sessionsLeft) sessions left"), symbol: "circle.dotted", isWarning: head.isWornOutSoon)
            } else if showsHead, reading.hasNoHead {
                row("Brush head", Text("No brush head attached"), symbol: "circle.dotted")
            }
            if let start = lastSession?.startedAt {
                row("Last brushing", Text(.currentDate, format: .reference(to: start)), symbol: "clock")
            }
        }
        .foregroundStyle(.ink)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func row(
        _ title: LocalizedStringKey, _ value: Text, symbol: String, largeFont: Font = .title, isWarning: Bool = false
    ) -> some View {
        HStack(spacing: 10) {
            Image(systemName: symbol)
                .font(isLarge ? largeFont : .body)
                .foregroundStyle(isWarning ? .warning : .fresh)
                // The symbols have different widths, but the texts next to them start at one edge.
                .frame(width: (isLarge ? 36 : 26) * scale)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 0) {
                Text(title)
                    .font(.caption)
                    .foregroundStyle(.secondaryInk)
                value.font(.subheadline.weight(.semibold))
            }
        }
        .accessibilityElement(children: .combine)
    }
}

extension BrushingMode {
    var name: LocalizedStringResource {
        switch self {
        case .clean: "Clean"
        case .whitePlus: "White+"
        case .gumHealth: "Gum Health"
        case .deepCleanPlus: "Deep Clean+"
        case .tongueCare: "Tongue Care"
        case .sensitive: "Sensitive"
        case .dailyClean: "Daily Clean"
        case .gumCare: "Gum Care"
        case .whitening: "Whitening"
        case .intense: "Intense"
        case .superSensitive: "Super Sensitive"
        case .tongueClean: "Tongue Clean"
        case .smartAdapt: "Smart Adapt"
        case .gentleWhite: "Gentle White"
        }
    }
}

extension Intensity {
    var name: LocalizedStringResource {
        switch self {
        case .low: "low"
        case .medium: "medium"
        case .high: "high"
        }
    }
}

#Preview {
    let charging = {
        var reading = DemoBrush().reading
        reading.state = .charging
        return reading
    }()
    VStack(spacing: 40) {
        HandleValues(reading: DemoBrush().reading, lastSession: DemoBrush().sessions.first, isLarge: true)
        HandleValues(reading: DemoBrush(battery: 9).reading, showsHead: true)
        HandleValues(reading: charging, showsHead: true)
    }
    .padding()
    .background(.page)
}
