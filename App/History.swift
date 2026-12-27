import BrushKit
import Charts
import SwiftUI

/// The brushing time of each day, and below it the newest sessions.
struct History: View {
    let sessions: [StoredSession]
    let model: BrushModel?
    /// The chart ends with this day.
    let now: Date

    @Binding var range: Range
    let showAll: () -> Void

    enum Range: Int {
        case week = 7, month = 30
    }

    /// The page creates all rows at once. A lazy stack stops the scrolling for a moment when it adds a row.
    private static let rowCount = 10
    private static let chartHeight = 175.0

    /// Stripes for someone who cannot tell the colors apart.
    private nonisolated static let stripes = ImagePaint(image: Image(size: CGSize(width: 8, height: 8)) { context in
        context.fill(Path(CGRect(x: 0, y: 0, width: 8, height: 8)), with: .color(.pressure))
        context.fill(Path(CGRect(x: 0, y: 2.75, width: 8, height: 2.5)), with: .color(.white))
    })

    @Environment(\.locale) private var locale
    @Environment(\.accessibilityDifferentiateWithoutColor) private var differentiatesWithoutColor
    @ScaledMetric(relativeTo: .caption) private var legendDot = 7.0

    private var pressureStyle: AnyShapeStyle { differentiatesWithoutColor ? AnyShapeStyle(Self.stripes) : AnyShapeStyle(.pressure) }

    var body: some View {
        let days = days
        // After a trip over the date line, a session can have the date of tomorrow. The chart has no space for it.
        let shown = sessions.dated.filter { days.contains(BrushingStreak.day(of: $0.start)) }
        VStack(alignment: .leading, spacing: 16) {
            Text("History")
                .font(.title2.weight(.semibold))
                .accessibilityAddTraits(.isHeader)
            Picker("Time range", selection: $range) {
                Text("Week").tag(Range.week)
                Text("Month").tag(Range.month)
            }
            .pickerStyle(.segmented)
            summary(of: shown)
            VStack(alignment: .leading, spacing: 8) {
                chart(of: shown, on: days)
                legend
            }
            VStack(spacing: 0) {
                ForEach(sessions.prefix(Self.rowCount)) { session in
                    SessionRow(session: session, mode: model.flatMap(session.mode)).padding(.vertical, 10)
                    Divider()
                }
            }
            if sessions.count > Self.rowCount {
                Button(action: showAll) {
                    Text("Show All Sessions")
                        .foregroundStyle(.fresh)
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .contentShape(.rect)
                }
            }
        }
        .card()
    }

    /// The days of the chart. The last one is today. They start at the same time as the days of the streak.
    private var days: [Date] {
        let today = BrushingStreak.day(of: now)
        return (1 - range.rawValue ... 0).map { BrushingStreak.day($0, after: today) }
    }

    private func summary(of shown: [DatedSession]) -> some View {
        let sessions = shown.map(\.session)
        let average = Duration.seconds(sessions.reduce(0) { $0 + $1.duration } / max(sessions.count, 1))
        return VStack(alignment: .leading, spacing: 2) {
            Text("\(sessions.count) sessions in \(range.rawValue) days")
                .font(.headline)
            if !sessions.isEmpty {
                Text("\(average, format: .time(pattern: .minuteSecond)) on average")
                    .accessibilityLabel(Text("\(average.spoken) on average"))
                    .font(.subheadline)
                    .foregroundStyle(.secondaryInk)
            }
        }
        .accessibilityElement(children: .combine)
    }

    /// The labels of the chart do not take the language of the view on their own.
    private var dayFormat: Date.FormatStyle {
        let format = Date.FormatStyle(locale: locale)
        return range == .week ? format.weekday(.abbreviated) : format.day().month(.abbreviated)
    }

    private func chart(of shown: [DatedSession], on days: [Date]) -> some View {
        // VoiceOver says these names in the audio graph.
        let good = LocalizedStringResource("Good pressure").string(in: locale)
        let high = LocalizedStringResource("Excessive pressure").string(in: locale)
        return Chart(shown, id: \.start) { start, session in
            BarMark(x: .value(Text("Day"), BrushingStreak.day(of: start), unit: .day), y: .value(Text("Minutes"), Double(session.duration) / 60))
                .foregroundStyle(by: .value(Text("Pressure"), session.hadTooMuchPressure ? high : good))
        }
        .chartForegroundStyleScale(domain: [good, high], range: [AnyShapeStyle(.fresh), pressureStyle])
        .chartLegend(.hidden)
        .chartXScale(domain: days[0] ... BrushingStreak.day(days.count, after: days[0]))
        .chartXAxis {
            AxisMarks(values: .stride(by: .day, count: range == .week ? 1 : 7)) {
                AxisValueLabel(format: dayFormat, centered: range == .week).foregroundStyle(.secondaryInk)
            }
        }
        .chartYAxis {
            AxisMarks(values: .automatic(desiredCount: 4)) {
                AxisGridLine()
                AxisValueLabel().foregroundStyle(.secondaryInk)
            }
        }
        .chartYAxisLabel { Text("Minutes").foregroundStyle(.secondaryInk) }
        .frame(height: Self.chartHeight)
        // Larger labels would cover each other and leave no height for the bars. The summary and the sessions have the same data.
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        .accessibilityChildren { spokenDays(of: shown, on: days) }
    }

    /// The colors of the chart. It is not part of the chart, because it has space for large text. VoiceOver says the pressure of each day.
    private var legend: some View {
        let items = Group {
            legendItem("Good pressure", .fresh)
            legendItem("Excessive pressure", pressureStyle)
        }
        return ViewThatFits(in: .horizontal) {
            HStack(spacing: 8) { items }
            VStack(alignment: .leading, spacing: 4) { items }
        }
        .font(.caption)
        .foregroundStyle(.secondaryInk)
        .accessibilityHidden(true)
    }

    private func legendItem(_ name: LocalizedStringKey, _ style: some ShapeStyle) -> some View {
        // A small circle has no space for stripes.
        let size = differentiatesWithoutColor ? 2 * legendDot : legendDot
        return HStack(spacing: 0.6 * legendDot) {
            RoundedRectangle(cornerRadius: differentiatesWithoutColor ? 2 : legendDot / 2)
                .fill(style)
                .frame(width: size, height: size)
            Text(name)
        }
    }

    /// One element for each day with a brushing. A chart reads two brushings of a day as a range: "2 to 1.97".
    private func spokenDays(of shown: [DatedSession], on days: [Date]) -> some View {
        let sessions = Dictionary(grouping: shown) { BrushingStreak.day(of: $0.start) }
        return HStack(spacing: 0) {
            ForEach(days, id: \.self) { day in
                if let sessions = sessions[day] {
                    let time = Duration.seconds(sessions.reduce(0) { $0 + $1.session.duration })
                    let pressure: LocalizedStringKey = sessions.contains { $0.session.hadTooMuchPressure } ? "Excessive pressure" : "Good pressure"
                    Rectangle()
                        .accessibilityLabel(Text(day, format: .dateTime.weekday(.wide).day().month(.wide)))
                        .accessibilityValue(Text("\(time.spoken), \(Text(pressure))"))
                } else {
                    Color.clear
                }
            }
        }
        // As high as the chart, so that a finger finds a day.
        .frame(height: Self.chartHeight)
    }
}

/// The list of all sessions, for a sheet.
struct AllSessions: View {
    let sessions: [StoredSession]
    let model: BrushModel?

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List(sessions) { session in
                SessionRow(session: session, mode: model.flatMap(session.mode))
            }
            .foregroundStyle(.ink)
            .scrollContentBackground(.hidden)
            .background(.page)
            .navigationTitle("All Sessions")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done", role: .confirm) { dismiss() } }
            }
        }
        .tint(.fresh)
    }
}

private typealias DatedSession = (start: Date, session: StoredSession)

private extension [StoredSession] {
    var dated: [DatedSession] { compactMap { session in session.localStart().map { ($0, session) } } }
}

private struct SessionRow: View {
    let session: StoredSession
    let mode: BrushingMode?

    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(alignment: .firstTextBaseline) {
                if let start = session.localStart() {
                    Text(start, format: .dateTime.weekday().day().month().hour().minute())
                        .accessibilityLabel(Text(start, format: .dateTime.weekday(.wide).day().month(.wide).hour().minute()))
                } else {
                    Text("Date unknown")
                }
                Spacer()
                Text(Duration.seconds(session.duration), format: .time(pattern: .minuteSecond))
                    .monospacedDigit()
                    .accessibilityLabel(Duration.seconds(session.duration).spoken)
            }
            .font(.subheadline.weight(.medium))
            line {
                if let mode { Text(mode.name).inEnglish.foregroundStyle(.secondaryInk) }
                if !typeSize.isAccessibilitySize { Spacer() }
                if let pressure = session.pressureSeconds, session.hadTooMuchPressure {
                    let seconds = max(1, Int(pressure.rounded()))
                    // Not a label: a list gives its symbol too much space, and starts the line below the row at its text.
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Image(systemName: "exclamationmark.triangle.fill").accessibilityHidden(true)
                        Text("**\(seconds)s** excessive pressure")
                            .accessibilityLabel(Text("\(Text("Excessive pressure")), \(Duration.seconds(seconds).spoken)"))
                            // Without this, a list cuts off the end of a text with three lines.
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .foregroundStyle(.warning)
                }
            }
            .font(.footnote)
        }
        .accessibilityElement(children: .combine)
    }

    /// The mode and the warning. With the largest text, the warning is below the mode.
    private var line: AnyLayout {
        typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 2)) : AnyLayout(HStackLayout(alignment: .firstTextBaseline))
    }
}

#Preview {
    @Previewable @State var range = History.Range.week
    ScrollView { History(sessions: DemoBrush().sessions, model: DemoBrush().reading.model, now: .now, range: $range) {}.padding() }
        .background(.page)
}
