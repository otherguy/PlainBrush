import BrushKit
import Charts
import SwiftUI

/// The brushing time of each day, and below it the newest sessions with a date.
struct History: View {
    let sessions: [StoredSession]
    let model: BrushModel?
    /// The chart ends with this day.
    let now: Date

    private enum Range: Int {
        case week = 7, month = 30
    }

    /// The page creates all rows at once. A lazy stack stops the scrolling for a moment when it adds a row.
    private static let rowCount = 10

    @State private var range = Range.week
    @State private var showsAll = false
    @Environment(\.locale) private var locale

    private var dated: [(start: Date, session: StoredSession)] {
        sessions.compactMap { session in session.localStart().map { ($0, session) } }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("History")
                .font(.title2.weight(.semibold))
                .accessibilityAddTraits(.isHeader)
            Picker("Time range", selection: $range) {
                Text("Week").tag(Range.week)
                Text("Month").tag(Range.month)
            }
            .pickerStyle(.segmented)
            summary
            chart
            VStack(spacing: 0) {
                ForEach(dated.prefix(Self.rowCount), id: \.start) { start, session in
                    SessionRow(session: session, start: start, mode: model.flatMap(session.mode)).padding(.vertical, 10)
                    Divider()
                }
            }
            if dated.count > Self.rowCount {
                Button { showsAll = true } label: {
                    Text("Show All Sessions")
                        .foregroundStyle(.fresh)
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .contentShape(.rect)
                }
                .sheet(isPresented: $showsAll) { allSessions }
            }
        }
        .card()
    }

    private var allSessions: some View {
        NavigationStack {
            List(dated, id: \.start) { start, session in
                SessionRow(session: session, start: start, mode: model.flatMap(session.mode))
            }
            .foregroundStyle(.ink)
            .scrollContentBackground(.hidden)
            .background(.page)
            .navigationTitle("All Sessions")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done", role: .confirm) { showsAll = false } }
            }
        }
        .tint(.fresh)
    }

    /// The days of the chart, up to the end of today. They start at the same time as the days of the streak.
    private var days: ClosedRange<Date> {
        let today = BrushingStreak.day(of: now)
        let first = Calendar.current.date(byAdding: .day, value: 1 - range.rawValue, to: today) ?? today
        return first ... (Calendar.current.date(byAdding: .day, value: 1, to: today) ?? today)
    }

    /// After a trip over the date line, a session can have the date of tomorrow. The chart has no space for it.
    private var shown: [(start: Date, session: StoredSession)] {
        let days = days
        return dated.filter { (days.lowerBound ..< days.upperBound).contains(BrushingStreak.day(of: $0.start)) }
    }

    private var summary: some View {
        let sessions = shown.map(\.session)
        let average = sessions.reduce(0) { $0 + $1.duration } / max(sessions.count, 1)
        return VStack(alignment: .leading, spacing: 2) {
            Text("\(sessions.count) sessions in \(range.rawValue) days")
                .font(.headline)
            if !sessions.isEmpty {
                Text("\(Duration.seconds(average), format: .time(pattern: .minuteSecond)) on average")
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

    private var chart: some View {
        let good = LocalizedStringResource("Good pressure").string(in: locale)
        let high = LocalizedStringResource("Excessive pressure").string(in: locale)
        let spokenFormat = Date.FormatStyle(locale: locale).weekday(.wide).day().month(.wide).hour().minute()
        return Chart(shown, id: \.start) { start, session in
            let time = Duration.seconds(session.duration)
            BarMark(x: .value(Text(verbatim: "Day"), BrushingStreak.day(of: start), unit: .day), y: .value(Text("Minutes"), Double(session.duration) / 60))
                .foregroundStyle(by: .value(Text(verbatim: "Pressure"), session.hadTooMuchPressure ? high : good))
                .accessibilityLabel(start.formatted(spokenFormat))
                .accessibilityValue(Text(verbatim: "\(time.formatted(.time(pattern: .minuteSecond))), \(session.hadTooMuchPressure ? high : good)"))
        }
        .chartForegroundStyleScale(domain: [good, high], range: [Color.fresh, Color.pressure])
        .chartXScale(domain: days)
        .chartXAxis {
            AxisMarks(values: .stride(by: .day, count: range == .week ? 1 : 7)) {
                AxisValueLabel(format: dayFormat, centered: range == .week)
            }
        }
        .chartYAxis {
            AxisMarks(values: .automatic(desiredCount: 4))
        }
        .chartYAxisLabel("Minutes")
        .frame(height: 200)
    }
}

private struct SessionRow: View {
    let session: StoredSession
    let start: Date
    let mode: BrushingMode?

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(start, format: .dateTime.weekday().day().month().hour().minute())
                    .font(.subheadline.weight(.medium))
                if let mode { Text(mode.name).font(.footnote).foregroundStyle(.secondaryInk) }
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 2) {
                Text(Duration.seconds(session.duration), format: .time(pattern: .minuteSecond))
                    .font(.subheadline.weight(.medium))
                    .monospacedDigit()
                if let pressure = session.pressureSeconds, session.hadTooMuchPressure {
                    Label("**\(max(1, Int(pressure.rounded())))s** excessive pressure", systemImage: "exclamationmark.triangle.fill")
                        .font(.footnote)
                        .foregroundStyle(.warning)
                }
            }
        }
        .accessibilityElement(children: .combine)
    }
}

#Preview {
    ScrollView { History(sessions: DemoBrush().sessions, model: DemoBrush().reading.model, now: .now).padding() }
        .background(.page)
}
