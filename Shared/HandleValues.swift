import BrushKit
import SwiftUI

/// The battery, the settings and the last session of a handle.
struct HandleValues: View {
    let reading: HandleReading
    var lastSession: StoredSession?
    /// For a page without the bristle ring.
    var showsHead = false
    var spacing: CGFloat = 10

    /// The symbols have different widths, but the texts next to them start at one edge.
    @ScaledMetric private var symbolWidth = 26

    var body: some View {
        VStack(alignment: .leading, spacing: spacing) {
            if let battery = reading.battery {
                // The symbols exist in steps of 25 %.
                let step = Int((Double(battery) / 25).rounded()) * 25
                row("Battery", Text(battery, format: .percent), symbol: "battery.\(step)percent", isWarning: battery < 20)
            }
            if let mode = reading.mode {
                let name = Text(mode.name)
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

    private func row(_ title: LocalizedStringKey, _ value: Text, symbol: String, isWarning: Bool = false) -> some View {
        Label {
            VStack(alignment: .leading, spacing: 0) {
                Text(title)
                    .font(.caption)
                    .foregroundStyle(.secondaryInk)
                value.font(.subheadline.weight(.semibold))
            }
        } icon: {
            Image(systemName: symbol)
                .foregroundStyle(isWarning ? .warning : .fresh)
                .frame(width: symbolWidth)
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
    VStack(spacing: 40) {
        HandleValues(reading: DemoBrush().reading, lastSession: DemoBrush().sessions.first)
        HandleValues(reading: DemoBrush(battery: 9).reading, showsHead: true)
    }
    .padding()
    .background(.page)
}
