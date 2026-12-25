import Foundation

/// The days of the current week, and the number of days in a row with a brushing in the morning and one in the evening.
///
/// A day starts at 4:00, so a brushing shortly after midnight belongs to the evening before. The evening starts at 15:00.
/// Each half of a day needs one minute of brushing. The time of day is the one of the place where the app loaded the session,
/// so a trip to another time zone does not end the streak.
public struct BrushingStreak: Equatable, Sendable {
    public struct Day: Equatable, Sendable {
        /// The first moment of the day in the calendar.
        public let date: Date
        public let hasMorning: Bool
        public let hasEvening: Bool
        /// False for a day until today when the handle can hold more sessions of it.
        public let isLoaded: Bool

        public var isComplete: Bool { hasMorning && hasEvening }
    }

    /// Seven days, from the first weekday of the calendar.
    public let week: [Day]
    /// The date of the current day, which is still the day before until 4:00.
    public let today: Date
    /// The number of complete days without a gap.
    public let length: Int

    /// - Parameter loadedAt: The time when the app loaded the sessions, or nil when they are up to date. This day and the
    ///   ones after it can still become complete, so they do not end the streak.
    public init(sessions: [StoredSession], loadedAt: Date? = nil, now: Date, calendar: Calendar = .current) {
        func day(_ days: Int, after date: Date) -> Date {
            calendar.startOfDay(for: calendar.date(byAdding: .day, value: days, to: date) ?? date)
        }
        var mornings: [Date: Int] = [:], evenings: [Date: Int] = [:]
        for session in sessions {
            guard var start = session.startedAt else { continue }
            if let offset = session.utcOffset { start += TimeInterval(offset - calendar.timeZone.secondsFromGMT(for: start)) }
            let date = Self.day(of: start, calendar: calendar)
            if (4 ..< 15).contains(calendar.component(.hour, from: start)) {
                mornings[date, default: 0] += session.duration
            } else {
                evenings[date, default: 0] += session.duration
            }
        }
        let today = Self.day(of: now, calendar: calendar), lastLoadedDay = Self.day(of: loadedAt ?? now, calendar: calendar)
        func status(of date: Date) -> Day {
            Day(
                date: date, hasMorning: mornings[date, default: 0] >= 60, hasEvening: evenings[date, default: 0] >= 60,
                isLoaded: date < lastLoadedDay || lastLoadedDay == today || date > today
            )
        }
        self.today = today
        let firstDay = calendar.dateInterval(of: .weekOfYear, for: today)?.start ?? today
        week = (0 ..< 7).map { status(of: day($0, after: firstDay)) }
        length = sequence(first: status(of: today)) { status(of: day(-1, after: $0.date)) }
            .drop { $0.date >= lastLoadedDay && !$0.isComplete }
            .prefix(while: \.isComplete).count
    }

    /// The day of a brushing: until 4:00 it is still the day before.
    public static func day(of date: Date, calendar: Calendar = .current) -> Date {
        let isNight = calendar.component(.hour, from: date) < 4
        return calendar.startOfDay(for: calendar.date(byAdding: .day, value: isNight ? -1 : 0, to: date) ?? date)
    }
}
