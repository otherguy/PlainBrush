import BrushKit
import SwiftUI

/// Everything about one handle on one page.
struct BrushPage: View {
    enum Connection: Hashable {
        case demo, connected, bluetoothOff, unsupported
        /// The date is the time of the last known values.
        case searching(Date?)
        /// iOS does not allow this handle any more, for example because it was removed in the Settings app.
        case notAllowed
    }

    /// Tells the pages of several handles apart.
    var title: String?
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
                VStack(spacing: 4) {
                    if let title {
                        Text(verbatim: title)
                            .font(.headline)
                            .lineLimit(1)
                            .accessibilityAddTraits(.isHeader)
                    }
                    ConnectionLabel(connection: connection, loadingProgress: loadingProgress)
                }
                .foregroundStyle(.ink)
                // The button for the settings is next to these texts.
                .padding(.horizontal, 64)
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
                if sessions.contains(where: { $0.startedAt != nil }) { History(sessions: sessions, model: reading.model).padding(.horizontal) }
            }
            .padding(.vertical)
            // The label at the top has one to three lines.
            .animation(.easeInOut(duration: 0.45), value: [connection, loadingProgress == nil] as [AnyHashable])
        }
        .background(.page)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(title.map { Text(verbatim: $0) } ?? Text(color.name))
    }

    private var brush: some View {
        FloatingBrush(color: color, reading: reading)
    }

    private var values: some View {
        VStack(spacing: 20) {
            if reading.isBrushing {
                RoutineRing(reading: reading)
                    .sensoryFeedback(.warning, trigger: reading.pressure?.isTooHigh == true) { _, isTooHigh in isTooHigh }
            } else if let head = reading.head {
                BristleRing(head: head, sessions: sessions)
                HeadLabel(head: head, handle: reading)
            } else {
                EmptyRing(hasNoHead: reading.hasNoHead)
            }
            HandleValues(reading: reading, lastSession: reading.isBrushing ? nil : sessions.first)
        }
        .animation(.easeInOut(duration: 0.45), value: [reading.isBrushing, reading.hasNoHead, reading.head == nil])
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
                label.font(.subheadline.weight(.medium))
                if case let .searching(date?) = connection {
                    Text("Last connected \(.currentDate, format: .reference(to: date))")
                        .font(.footnote)
                        .foregroundStyle(.secondaryInk)
                }
            }
        }
        .multilineTextAlignment(.center)
        // Larger text does not fit next to the button for the settings.
        .dynamicTypeSize(...DynamicTypeSize.accessibility3)
    }

    private var label: Label<Text, Image> {
        switch connection {
        case .demo: Label("Demo brush", systemImage: "sparkles")
        case .connected: Label("Connected", systemImage: "checkmark.circle.fill")
        case .bluetoothOff: Label("Turn on Bluetooth to connect to your brush", systemImage: "exclamationmark.triangle.fill")
        case .unsupported: Label("This device has no Bluetooth", systemImage: "exclamationmark.triangle.fill")
        case .searching: Label("Pick up your brush to connect", systemImage: "antenna.radiowaves.left.and.right")
        case .notAllowed: Label("iOS no longer allows this brush. Add it again.", systemImage: "exclamationmark.triangle.fill")
        }
    }
}

extension BrushPage {
    init(_ demo: DemoBrush, addBrush: @escaping () -> Void) {
        self.init(color: .purple, reading: demo.reading, sessions: demo.sessions, connection: .demo, addBrush: addBrush)
    }
}

#Preview("Demo") { BrushPage(DemoBrush()) {} }
#Preview("No head") { BrushPage(DemoBrush(ringID: nil)) {} }
#Preview("Unknown head, low battery") { BrushPage(DemoBrush(ringID: 99, battery: 15)) {} }
#Preview("Brushing, too much pressure") {
    let demo = DemoBrush(elapsed: 47, hasTooMuchPressure: true)
    BrushPage(color: .blue, reading: demo.reading, sessions: demo.sessions, connection: .connected) {}
}

#Preview("New brush") { BrushPage(color: .white, reading: HandleReading(), sessions: [], connection: .searching(nil)) {} }
