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
            HStack(spacing: 6) {
                ForEach(streak.week, id: \.date) { day in
                    VStack(spacing: 6) {
                        weekday(of: day, isToday: day.date == streak.today)
                        DayBadge(day: day)
                    }
                    .frame(maxWidth: .infinity)
                    .opacity(day.date > streak.today ? 0.6 : 1)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(Text(day.date, format: .dateTime.weekday(.wide).day().month(.wide)))
                    .accessibilityValue(DayBadge.spokenValue(of: day))
                    .accessibilityHidden(day.date > streak.today)
                }
            }
        }
        .card()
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
        // One letter has space for the largest text.
        Text(day.date, format: .dateTime.weekday(typeSize.isAccessibilitySize ? .narrow : .abbreviated))
            .font(.caption.weight(.semibold))
            .lineLimit(1)
            .minimumScaleFactor(0.5)
            .foregroundStyle(isToday ? .white : .secondaryInk)
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background { if isToday { Capsule().fill(.fresh) } }
    }
}

/// A ring of two halves, the left one for the morning and the right one for the evening. A day with both has a check mark,
/// and a day that the app has not loaded completely has a question mark.
private struct DayBadge: View {
    let day: BrushingStreak.Day

    var body: some View {
        ZStack {
            half(isDone: day.hasMorning)
            half(isDone: day.hasEvening).scaleEffect(x: -1)
            if day.isComplete {
                Circle()
                    .fill(.complete)
                    .padding(6)
                Image(systemName: "checkmark")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(.white)
            } else if !day.isLoaded {
                Image(systemName: "questionmark")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(.used)
            } else if day.hasMorning || day.hasEvening {
                Image(systemName: day.hasMorning ? "sun.max.fill" : "moon.fill")
                    .font(.system(size: 14, weight: .semibold))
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

    static func spokenValue(of day: BrushingStreak.Day) -> Text {
        switch (day.hasMorning, day.hasEvening) {
        case (true, true): Text("Morning and evening")
        case _ where !day.isLoaded: Text("Not loaded yet")
        case (true, false): Text("Only in the morning")
        case (false, true): Text("Only in the evening")
        case (false, false): Text("No brushing")
        }
    }
}

#Preview {
    let demo = DemoBrush()
    StreakCard(sessions: demo.sessions, loadedAt: nil, now: .now)
        .padding()
        .background(.page)
}
