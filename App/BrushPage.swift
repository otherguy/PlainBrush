import BrushKit
import SwiftUI

/// Everything about one handle on one page.
struct BrushPage: View {
    enum Connection: Equatable {
        case demo, connected, bluetoothOff, unsupported
        /// The date is the time of the last known values.
        case searching(Date?)
        /// iOS does not allow this handle any more, for example because it was removed in the Settings app.
        case notAllowed
    }

    let color: HandleColor
    let reading: HandleReading
    let sessions: [StoredSession]
    let connection: Connection
    /// How much of the memory of the handle is loaded, or nil when no load is in progress.
    var loadingProgress: Double?
    let addBrush: () -> Void

    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                ConnectionLabel(connection: connection, loadingProgress: loadingProgress)
                if typeSize.isAccessibilitySize {
                    brush.frame(height: 360)
                    values
                } else {
                    HStack(spacing: 0) {
                        brush.containerRelativeFrame(.horizontal) { width, _ in width * 0.4 }
                        values
                    }
                    .containerRelativeFrame(.vertical) { height, _ in min(height * 0.8, 600) }
                }
                if connection == .demo || connection == .notAllowed {
                    AddBrushButton(action: addBrush).padding(.horizontal)
                }
                if !sessions.isEmpty { History(sessions: sessions, model: reading.model).padding(.horizontal) }
            }
            .padding(.vertical)
        }
        .background(.page)
    }

    private var brush: some View {
        FloatingBrush(
            handle: "diamondclean-9000", color: color, battery: reading.battery, head: reading.head.map(HeadLook.init)
        )
    }

    private var values: some View {
        VStack(spacing: 20) {
            if reading.isBrushing {
                RoutineRing(reading: reading)
            } else {
                if let head = reading.head {
                    BristleRing(head: head, sessions: sessions)
                    HeadLabel(head: head, handle: reading)
                }
                HandleValues(reading: reading, lastSession: sessions.first)
            }
        }
        .padding(typeSize.isAccessibilitySize ? .horizontal : .trailing)
        .frame(maxWidth: .infinity)
    }
}

/// The state of the connection, and what the user can do about it.
private struct ConnectionLabel: View {
    let connection: BrushPage.Connection
    let loadingProgress: Double?

    var body: some View {
        VStack(spacing: 2) {
            if let loadingProgress {
                ProgressView(value: loadingProgress) { Text("Loading your sessions") }
                    .tint(.fresh)
                    .frame(maxWidth: 220)
            } else {
                Label { title } icon: { Image(systemName: symbol) }
                    .font(.subheadline.weight(.medium))
                if case let .searching(date?) = connection {
                    Text("Last connected \(date, format: .relative(presentation: .named))")
                        .font(.footnote)
                        .foregroundStyle(.secondaryInk)
                }
            }
        }
        .foregroundStyle(.ink)
        .multilineTextAlignment(.center)
        .padding(.horizontal)
    }

    private var title: Text {
        switch connection {
        case .demo: Text("Demo brush")
        case .connected: Text("Connected")
        case .bluetoothOff: Text("Turn on Bluetooth to connect to your brush")
        case .unsupported: Text("This device has no Bluetooth")
        case .searching: Text("Press the power button on your brush")
        case .notAllowed: Text("iOS no longer allows this brush. Add it again.")
        }
    }

    private var symbol: String {
        switch connection {
        case .demo: "sparkles"
        case .connected: "checkmark.circle.fill"
        case .bluetoothOff, .unsupported, .notAllowed: "exclamationmark.triangle.fill"
        case .searching: "power"
        }
    }
}

extension BrushPage {
    init(_ demo: DemoBrush, addBrush: @escaping () -> Void) {
        self.init(color: .purple, reading: demo.reading, sessions: demo.sessions, connection: .demo, addBrush: addBrush)
    }
}

#Preview("Demo") { BrushPage(DemoBrush()) {} }
#Preview("Unknown head, low battery") { BrushPage(DemoBrush(ringID: 99, battery: 15)) {} }
#Preview("Brushing, too much pressure") {
    let demo = DemoBrush(elapsed: 47, hasTooMuchPressure: true)
    BrushPage(color: .blue, reading: demo.reading, sessions: demo.sessions, connection: .connected) {}
}

#Preview("New brush") { BrushPage(color: .white, reading: HandleReading(), sessions: [], connection: .searching(nil)) {} }
