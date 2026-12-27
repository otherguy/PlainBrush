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
    var title: Text?
    let color: HandleColor
    let reading: HandleReading
    let sessions: [StoredSession]
    let connection: Connection
    /// The time when the app read the sessions, or nil when they are up to date.
    var loadedAt: Date?
    /// How much of the memory of the handle is loaded, or nil when no load is in progress.
    var loadingProgress: Double?
    let addBrush: () -> Void

    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.horizontalSizeClass) private var widthClass

    // These stay the same when the page changes between one and two columns.
    @State private var historyRange = History.Range.week
    @State private var showsAllSessions = false

    @State private var firstScreen = FirstScreen()
    private nonisolated static let spacing: CGFloat = 24
    /// The space next to the home indicator is empty, so the last card of the first screen can end in it.
    private nonisolated static let bottomOverlap: CGFloat = 10

    /// What the user sees of a column before the first scroll.
    private nonisolated struct FirstScreen: Equatable {
        var size = CGSize.zero
        /// The home indicator, and the dots of several pages above it.
        var bottomInset: CGFloat = 0

        var height: CGFloat { size.height + min(bottomOverlap, bottomInset) }
        /// From the last card to the next one, which starts below the edge of the screen.
        var gap: CGFloat { max(spacing, bottomInset - bottomOverlap) }
    }

    var body: some View {
        Columns(hasTwo: hasTwoColumns) {
            firstColumn
        } second: {
            column {
                streak
                if !sessions.isEmpty { history }
            }
        }
        .background(.page)
        .sheet(isPresented: $showsAllSessions) { AllSessions(sessions: sessions, model: reading.model) }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(title ?? Text(verbatim: ""))
    }

    private var hasTwoColumns: Bool { widthClass.hasTwoColumns }

    private var firstColumn: some View {
        column {
            VStack(spacing: Self.spacing) {
                overview
                if !hasTwoColumns, hasDates { streak }
            }
            // One column: the streak ends at the bottom of the first screen, and the history starts below it. With the button for a new
            // brush, the content of a small screen is higher than this. Two columns: the brush does not touch the second one when that
            // is below it.
            .frame(minHeight: hasTwoColumns ? max(0, firstScreen.size.height - Self.spacing) : firstScreen.height, alignment: .top)
            .padding(.bottom, hasTwoColumns ? 0 : firstScreen.gap - Self.spacing)
            if !hasTwoColumns, !sessions.isEmpty { history }
        }
        .onGeometryChange(for: FirstScreen.self) {
            FirstScreen(size: $0.size, bottomInset: $0.safeAreaInsets.bottom)
        } action: { firstScreen = $0 }
    }

    private func column(@ViewBuilder content: () -> some View) -> some View {
        ScrollView {
            VStack(spacing: Self.spacing, content: content)
                .padding(.bottom)
                // The label at the top has one to three lines.
                .animation(.easeInOut(duration: 0.45), value: [connection, loadingProgress == nil] as [AnyHashable])
        }
    }

    private var streak: some View {
        // Before the first load, the app knows nothing about the days of this week, so they get a question mark.
        StreakCard(sessions: sessions, loadedAt: loadedAt ?? (hasDates ? nil : hour.addingTimeInterval(-8 * 86400)), now: hour)
            .padding(.horizontal)
    }

    private var history: some View {
        History(sessions: sessions, model: reading.model, now: hour, range: $historyRange) { showsAllSessions = true }
            .padding(.horizontal)
    }

    /// The state of the brush and the wear of its head.
    private var overview: some View {
        VStack(spacing: Self.spacing) {
            VStack(spacing: 4) {
                if let title {
                    title
                        .font(.headline)
                        .lineLimit(typeSize.isAccessibilitySize ? 2 : 1)
                        .multilineTextAlignment(.center)
                        .accessibilityAddTraits(.isHeader)
                }
                ConnectionLabel(connection: connection, loadingProgress: loadingProgress)
            }
            .foregroundStyle(.ink)
            .padding(.horizontal)
            if typeSize.isAccessibilitySize {
                brush.frame(height: 360)
                values
            } else {
                HStack(spacing: 0) {
                    brush.containerRelativeFrame(.horizontal) { width, _ in width * 0.4 }
                    values
                }
                .frame(maxHeight: 600)
            }
            if connection == .demo || connection == .notAllowed {
                AddBrushButton(action: addBrush).padding(.horizontal)
            }
        }
    }

    private var hasDates: Bool { sessions.contains { $0.startedAt != nil } }

    /// The start of the current hour. With the exact time, the cards would change each time that the brush reports a value.
    private var hour: Date { Calendar.current.dateInterval(of: .hour, for: .now)?.start ?? .now }

    private var brush: some View {
        FloatingBrush(color: color, reading: reading)
    }

    private var values: some View {
        // The upper of two columns is wide and low.
        let isSideBySide = hasTwoColumns && firstScreen.size.width > firstScreen.size.height && !typeSize.isAccessibilitySize
        let layout = isSideBySide ? AnyLayout(HStackLayout(spacing: 24)) : AnyLayout(VStackLayout(spacing: 12))
        return layout {
            BrushingStage(reading: reading) {
                if let head = reading.head {
                    VStack(spacing: 12) {
                        BristleRing(head: head, sessions: sessions)
                        HeadLabel(head: head, handle: reading)
                    }
                } else {
                    EmptyRing(reason: reading.hasNoHead ? .noHead : reading.hasNoHeadReminder ? .noReminder : nil)
                }
            }
            .sensoryFeedback(.warning, trigger: reading.pressure?.isTooHigh == true) { _, isTooHigh in isTooHigh }
            if !isSideBySide { Spacer(minLength: 4) }
            HandleValues(reading: reading, lastSession: reading.isBrushing ? nil : sessions.first, isLarge: true)
        }
        .animation(.easeInOut(duration: 0.45), value: [reading.isBrushing, reading.hasNoHead, reading.head == nil])
        .padding(typeSize.isAccessibilitySize ? .horizontal : .trailing)
        .frame(maxWidth: .infinity)
    }
}

extension SavedHandle {
    /// The name from the user, or else the name of the model.
    var shownTitle: Text { name.map { Text(verbatim: $0) } ?? modelTitle }

    /// The model is not known before the first connection.
    var modelTitle: Text { history.reading.model?.family.name.map { Text(verbatim: $0).inEnglish } ?? Text("Your Brush") }
}

extension View {
    /// A bright area for the content below the brush.
    func card() -> some View {
        foregroundStyle(.ink)
            .padding(20)
            .background(.white.opacity(0.65), in: .rect(cornerRadius: 28))
    }
}

extension UserInterfaceSizeClass? {
    /// Only the open screen of an iPhone Duo is wide enough.
    var hasTwoColumns: Bool {
        if #available(iOS 27.1, *) {
            self == .regular
        } else {
            false
        }
    }
}

/// Two columns that keep their distance from the fold, or only the first one. That one stays the same view when the phone folds,
/// because a new 3D brush would need time to draw.
struct Columns<First: View, Second: View>: View {
    let hasTwo: Bool
    @ViewBuilder let first: First
    @ViewBuilder let second: Second

    var body: some View {
        if #available(iOS 27.1, *) {
            // Without an axis, the view shows only its first content.
            let axes: Axis.Set = hasTwo ? [.horizontal, .vertical] : []
            ArrangementView { first } secondary: { second }.arrangementViewStyle(.split.axes(axes))
        } else {
            first
        }
    }
}

/// The state of the connection, and what the user can do about it.
private struct ConnectionLabel: View {
    let connection: BrushPage.Connection
    let loadingProgress: Double?

    @Environment(\.locale) private var locale

    var body: some View {
        VStack(spacing: 2) {
            if let loadingProgress {
                ProgressView(value: loadingProgress) { Text("Loading your sessions") }
                    // Without a value, VoiceOver gets the percent sign.
                    .accessibilityValue(Text("\(Int((loadingProgress * 100).rounded())) percent"))
                    .tint(.fresh)
                    .frame(maxWidth: 220)
            } else {
                Label(state.text, systemImage: state.symbol)
                    .font(.subheadline.weight(.medium))
                if case let .searching(date?) = connection {
                    Text("Last connected \(.currentDate, format: .reference(to: date))")
                        .font(.footnote)
                        .foregroundStyle(.secondaryInk)
                }
            }
        }
        .multilineTextAlignment(.center)
        // So that the user hears that the app has found the brush. A page that is not on the screen can only get the last two states.
        .onChange(of: connection) {
            switch connection {
            case .connected, .bluetoothOff, .unsupported, .demo: state.text.announce(in: locale)
            case .searching, .notAllowed: break
            }
        }
    }

    private var state: (text: LocalizedStringResource, symbol: String) {
        switch connection {
        case .demo: ("Demo brush", "sparkles")
        case .connected: ("Connected", "checkmark.circle.fill")
        case .bluetoothOff: ("Turn on Bluetooth to connect to your brush", "exclamationmark.triangle.fill")
        case .unsupported: ("This device has no Bluetooth", "exclamationmark.triangle.fill")
        case .searching: ("Pick up your brush to connect", "antenna.radiowaves.left.and.right")
        case .notAllowed: ("iOS no longer allows this brush. Add it again.", "exclamationmark.triangle.fill")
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
