import BrushKit
import SwiftUI

/// How many days in a row had a brushing in the morning and in the evening, and the days of the current week.
struct StreakCard: View {
    let sessions: [StoredSession]
    /// The time when the app read the sessions, or nil when they are up to date.
    let loadedAt: Date?
    let now: Date

    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let streak = BrushingStreak(sessions: sessions, loadedAt: loadedAt, now: now)
        VStack(alignment: .leading, spacing: 16) {
            ViewThatFits(in: .horizontal) {
                HStack {
                    title
                    Spacer()
                    length(of: streak)
                }
                VStack(alignment: .leading, spacing: 8) {
                    title
                    length(of: streak)
                }
            }
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isHeader)
            if typeSize.isAccessibilitySize {
                list(of: streak.week.filter { $0.date <= streak.today })
            } else {
                HStack(spacing: 6) {
                    ForEach(streak.week, id: \.date) { day in
                        VStack(spacing: 6) {
                            weekday(of: day, isToday: day.date == streak.today)
                            DayBadge(day: day).opacity(day.date > streak.today ? 0.6 : 1)
                        }
                        .frame(maxWidth: .infinity)
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel(Text(day.date, format: .dateTime.weekday(.wide).day().month(.wide)))
                        .accessibilityValue(day.brushings)
                        .accessibilityHidden(day.date > streak.today)
                    }
                }
            }
        }
        .card()
    }

    /// Seven days next to each other have no space for the largest text, so each one gets a row that says what its badge shows.
    private func list(of days: [BrushingStreak.Day]) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            ForEach(days, id: \.date) { day in
                HStack(spacing: 16) {
                    DayBadge(day: day).accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(day.date, format: .dateTime.weekday(.wide)).font(.headline)
                        day.brushings.font(.subheadline).foregroundStyle(.secondaryInk)
                    }
                }
                .accessibilityElement(children: .combine)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var title: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("Brushing Streak").font(.title2.weight(.semibold))
            Text("Every morning and evening")
                .font(.subheadline)
                .foregroundStyle(.secondaryInk)
        }
    }

    private func length(of streak: BrushingStreak) -> some View {
        Text("\(streak.length) days")
            .font(.system(.title, design: .rounded, weight: .semibold))
            .monospacedDigit()
            .contentTransition(.numericText(value: Double(streak.length)))
    }

    private func weekday(of day: BrushingStreak.Day, isToday: Bool) -> some View {
        // With large text, only one letter has enough space.
        Text(day.date, format: .dateTime.weekday(typeSize >= .xxLarge ? .narrow : .abbreviated))
            .font(.caption.weight(.semibold))
            .lineLimit(1)
            .minimumScaleFactor(0.5)
            .foregroundStyle(isToday ? .onMark : .secondaryInk)
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background { if isToday { Capsule().fill(.fresh) } }
    }
}

private extension BrushingStreak.Day {
    /// The brushings of the day in words.
    var brushings: Text {
        switch (hasMorning, hasEvening) {
        case (true, true): Text("Morning and evening")
        case _ where !isLoaded: Text("Not loaded yet")
        case (true, false): Text("Only in the morning")
        case (false, true): Text("Only in the evening")
        case (false, false): Text("No brushing")
        }
    }
}

/// A ring of two halves, the left one for the morning and the right one for the evening. A day with both has a check mark,
/// and a day that the app has not loaded completely has a question mark.
private struct DayBadge: View {
    let day: BrushingStreak.Day

    @ScaledMetric(relativeTo: .caption) private var scaledSymbolSize = 13.0

    /// The ring does not grow with the text.
    private var symbolSize: Double { min(scaledSymbolSize, 20) }

    var body: some View {
        ZStack {
            half(isDone: day.hasMorning)
            half(isDone: day.hasEvening).scaleEffect(x: -1)
            if day.isComplete {
                Circle()
                    .fill(.complete)
                    .padding(6)
                Image(systemName: "checkmark")
                    .font(.system(size: symbolSize, weight: .bold))
                    .foregroundStyle(.onMark)
            } else if !day.isLoaded {
                Image(systemName: "questionmark")
                    .font(.system(size: symbolSize, weight: .semibold))
                    .foregroundStyle(.used)
            } else if day.hasMorning || day.hasEvening {
                Image(systemName: day.hasMorning ? "sun.max.fill" : "moon.fill")
                    .font(.system(size: symbolSize + 1, weight: .semibold))
                    .foregroundStyle(.fresh)
            }
        }
        .aspectRatio(1, contentMode: .fit)
        .frame(maxWidth: 40)
    }

    private func half(isDone: Bool) -> some View {
        Circle()
            .trim(from: 0.29, to: 0.71)
            .stroke(
                isDone ? (day.isComplete ? .complete : .fresh) : .used.opacity(0.25), style: StrokeStyle(lineWidth: 3, lineCap: .round)
            )
            .padding(1.5)
    }
}

#Preview {
    let demo = DemoBrush()
    StreakCard(sessions: demo.sessions, loadedAt: nil, now: .now)
        .padding()
        .background(.page)
}
