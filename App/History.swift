import BrushKit
import Charts
import SwiftUI

/// The brushing time of each day, and below it all sessions.
struct History: View {
    let sessions: [StoredSession]
    let model: BrushModel?

    private enum Range: Int {
        case week = 7, month = 30
    }

    @State private var range = Range.week

    private var dated: [(start: Date, session: StoredSession)] {
        sessions.compactMap { session in session.startedAt.map { ($0, session) } }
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
            LazyVStack(spacing: 0) {
                ForEach(dated, id: \.start) { start, session in
                    SessionRow(session: session, start: start, mode: model.flatMap(session.mode))
                    Divider()
                }
            }
            let undated = sessions.count - dated.count
            if undated > 0 {
                Text("^[\(undated) session](inflect: true) without a date, from before the clock of the brush was set.")
                    .font(.footnote)
                    .foregroundStyle(.secondaryInk)
            }
        }
        .foregroundStyle(.ink)
        .padding(20)
        .background(.white.opacity(0.65), in: .rect(cornerRadius: 28))
    }

    /// The days of the chart, up to the end of today.
    private var days: ClosedRange<Date> {
        let today = Calendar.current.startOfDay(for: .now)
        let first = Calendar.current.date(byAdding: .day, value: 1 - range.rawValue, to: today) ?? today
        return first ... (Calendar.current.date(byAdding: .day, value: 1, to: today) ?? today)
    }

    private var shown: [(start: Date, session: StoredSession)] { dated.filter { days.contains($0.start) } }

    private var summary: some View {
        let sessions = shown.map(\.session)
        let average = sessions.reduce(0) { $0 + $1.duration } / max(sessions.count, 1)
        return VStack(alignment: .leading, spacing: 2) {
            Text("^[\(sessions.count) session](inflect: true) in \(range.rawValue) days")
                .font(.headline)
            if !sessions.isEmpty {
                Text("\(Duration.seconds(average), format: .time(pattern: .minuteSecond)) on average")
                    .font(.subheadline)
                    .foregroundStyle(.secondaryInk)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private var chart: some View {
        Chart(shown, id: \.start) { start, session in
            let pressure = Double(session.pressureSeconds ?? 0) / 60
            BarMark(x: .value("Day", start, unit: .day), y: .value("Minutes", Double(session.duration) / 60 - pressure))
                .foregroundStyle(by: .value("Kind", "Brushing"))
            BarMark(x: .value("Day", start, unit: .day), y: .value("Minutes", pressure))
                .foregroundStyle(by: .value("Kind", "Too much pressure"))
        }
        .chartForegroundStyleScale(["Brushing": Color.fresh, "Too much pressure": Color.pressure])
        .chartXScale(domain: days)
        .chartXAxis {
            AxisMarks(values: .stride(by: .day, count: range == .week ? 1 : 7)) {
                AxisValueLabel(format: range == .week ? .dateTime.weekday(.abbreviated) : .dateTime.day().month(.abbreviated), centered: range == .week)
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
                if let pressure = session.pressureSeconds, pressure > 0 {
                    Label("\(max(1, Int(pressure.rounded()))) s too much pressure", systemImage: "exclamationmark.triangle.fill")
                        .font(.footnote)
                        .foregroundStyle(.warning)
                }
            }
        }
        .padding(.vertical, 10)
        .accessibilityElement(children: .combine)
    }
}

#Preview {
    ScrollView { History(sessions: DemoBrush().sessions, model: DemoBrush().reading.model).padding() }
        .background(.page)
}
