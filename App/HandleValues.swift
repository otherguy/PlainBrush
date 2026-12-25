import BrushKit
import SwiftUI

/// The values of a handle that is not brushing.
struct HandleValues: View {
    let reading: HandleReading
    let lastSession: StoredSession?

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if let battery = reading.battery {
                row("Battery", symbol: symbol(battery: battery), isWarning: battery < 20) {
                    Text(Double(battery) / 100, format: .percent)
                }
            }
            if let mode = reading.mode {
                row("Mode", symbol: "dial.medium") {
                    if let intensity = reading.intensity {
                        Text("\(Text(mode.name)), \(Text(intensity.name))")
                    } else {
                        Text(mode.name)
                    }
                }
            }
            if let lastSession, let start = lastSession.startedAt {
                row("Last brushing", symbol: "clock") {
                    Text(start, format: .relative(presentation: .named))
                }
            }
        }
        .foregroundStyle(.ink)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func row(
        _ title: LocalizedStringKey, symbol: String, isWarning: Bool = false, @ViewBuilder value: () -> some View
    ) -> some View {
        Label {
            VStack(alignment: .leading, spacing: 0) {
                Text(title)
                    .font(.caption)
                    .foregroundStyle(.secondaryInk)
                value().font(.subheadline.weight(.semibold))
            }
        } icon: {
            Image(systemName: symbol).foregroundStyle(isWarning ? .warning : .fresh)
        }
        .accessibilityElement(children: .combine)
    }

    private func symbol(battery: Int) -> String {
        switch battery {
        case ..<13: "battery.0percent"
        case ..<38: "battery.25percent"
        case ..<63: "battery.50percent"
        case ..<88: "battery.75percent"
        default: "battery.100percent"
        }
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
        HandleValues(reading: DemoBrush(battery: 9).reading, lastSession: nil)
    }
    .padding()
    .background(.page)
}
