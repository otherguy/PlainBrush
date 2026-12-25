@testable import BrushKit
import Foundation
import Testing

struct BrushingStreakTests {
    private let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/Vienna")!
        calendar.firstWeekday = 2
        return calendar
    }()

    /// A time in December 2026. The 21st is a Monday.
    private func december(_ day: Int, _ hour: Int, _ minute: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour, minute: minute))!
    }

    private func session(at start: Date?, duration: Int = 120) -> StoredSession {
        var session = StoredSession(
            number: 1, startedAt: start ?? .distantPast, duration: duration, pressureSeconds: 0,
            head: .init(chipID: Data(), kind: nil, ringID: 0, useSeconds: 0)
        )
        session.startedAt = start
        return session
    }

    private func streak(_ starts: [Date], now: Date) -> BrushingStreak {
        BrushingStreak(sessions: starts.map { session(at: $0) }, now: now, calendar: calendar)
    }

    /// A brushing in the morning and one in the evening of each day.
    private func completeDays(_ days: ClosedRange<Int>) -> [Date] { days.flatMap { [december($0, 7), december($0, 22)] } }

    @Test func showsTheDaysOfTheWeekFromItsFirstWeekday() {
        let week = streak([december(21, 7), december(22, 22)] + completeDays(23 ... 23), now: december(24, 12)).week
        #expect(week.map(\.date) == (21 ... 27).map { december($0, 0) })
        #expect(week.map(\.hasMorning) == [true, false, true, false, false, false, false])
        #expect(week.map(\.hasEvening) == [false, true, true, false, false, false, false])
        #expect(week.map(\.isComplete) == [false, false, true, false, false, false, false])
        #expect(streak([], now: december(27, 12)).week.first?.date == december(21, 0))
    }

    @Test func countsTheCompleteDaysWithoutAGap() {
        #expect(streak([], now: december(24, 12)).length == 0)
        #expect(streak(completeDays(20 ... 21) + completeDays(23 ... 24), now: december(24, 23)).length == 2)
        #expect(streak(completeDays(10 ... 24), now: december(24, 23)).length == 15)
        #expect(streak(completeDays(20 ... 22), now: december(24, 12)).length == 0)
    }

    @Test func doesNotEndBeforeTodayIsOver() {
        let past = completeDays(21 ... 23)
        #expect(streak(past, now: december(24, 6)).length == 3)
        #expect(streak(past + [december(24, 7)], now: december(24, 12)).length == 3)
        #expect(streak(past + completeDays(24 ... 24), now: december(24, 23)).length == 4)
    }

    /// The handle can hold newer sessions when the app has not been connected since then.
    @Test func doesNotEndOnADayThatIsNotLoadedCompletely() {
        let sessions = (completeDays(20 ... 21) + [december(22, 7)]).map { session(at: $0) }
        func length(loadedOn day: Int) -> Int {
            BrushingStreak(sessions: sessions, loadedAt: december(day, 12), now: december(24, 12), calendar: calendar).length
        }
        #expect(length(loadedOn: 22) == 2)
        #expect(length(loadedOn: 23) == 0)
    }

    @Test func tellsWhichDaysAreNotLoadedCompletely() {
        func loadedDays(_ loadedAt: Date?) -> [Date] {
            BrushingStreak(sessions: [], loadedAt: loadedAt, now: december(24, 12), calendar: calendar)
                .week.filter(\.isLoaded).map(\.date)
        }
        #expect(loadedDays(december(22, 12)) == [21, 25, 26, 27].map { december($0, 0) })
        #expect(loadedDays(december(24, 7)).count == 7)
        #expect(loadedDays(nil).count == 7)
    }

    /// 7:00 and 22:00 in Vienna are 1:00 and 16:00 in New York, and 13:00 and 4:00 in Bangkok.
    @Test(arguments: ["America/New_York", "Asia/Bangkok"])
    func doesNotEndOnATripToAnotherTimeZone(identifier: String) throws {
        let sessions = completeDays(21 ... 23).map { start in
            var session = session(at: start)
            session.utcOffset = calendar.timeZone.secondsFromGMT(for: start)
            return session
        }
        var abroad = calendar
        abroad.timeZone = try #require(TimeZone(identifier: identifier))
        #expect(BrushingStreak(sessions: sessions, now: december(24, 12), calendar: abroad).length == 3)
        let hours = sessions.compactMap { $0.localStart(calendar: abroad) }.map { abroad.component(.hour, from: $0) }
        #expect(Set(hours) == [7, 22])
    }

    /// The clocks in New York change between the brushing in Vienna and the same time of day in New York.
    @Test func keepsTheTimeOfDayWhenTheClocksChangeAbroad() throws {
        let start = try #require(calendar.date(from: DateComponents(year: 2026, month: 11, day: 1, hour: 4, minute: 30)))
        var session = session(at: start)
        session.utcOffset = calendar.timeZone.secondsFromGMT(for: start)
        var abroad = calendar
        abroad.timeZone = try #require(TimeZone(identifier: "America/New_York"))
        let local = try abroad.dateComponents([.day, .hour, .minute], from: #require(session.localStart(calendar: abroad)))
        #expect(local == DateComponents(day: 1, hour: 4, minute: 30))
    }

    /// The hour of a brushing on the 24th, and the half of the day that it belongs to.
    @Test(arguments: [
        (4, 24, true), (12, 24, true), (14, 24, true), (15, 24, false), (23, 24, false), (0, 23, false), (3, 23, false)
    ])
    func countsALateEveningForTheDayBefore(hour: Int, day: Int, isMorning: Bool) {
        let week = streak([december(24, hour, 59)], now: december(24, 23)).week
        #expect(week.filter { $0.hasMorning || $0.hasEvening }.map(\.date) == [december(day, 0)])
        #expect(week.contains(where: \.hasMorning) == isMorning)
    }

    @Test func isStillYesterdayShortlyAfterMidnight() {
        let late = streak(completeDays(21 ... 27), now: december(28, 1))
        #expect(late.today == december(27, 0))
        #expect(late.week.first?.date == december(21, 0))
        #expect(late.length == 7)
        #expect(streak([], now: december(28, 4)).week.first?.date == december(28, 0))
    }

    @Test func needsOneMinuteOfBrushingInEachHalf() {
        func isComplete(_ sessions: StoredSession...) -> Bool {
            BrushingStreak(sessions: sessions, now: december(24, 23), calendar: calendar).length == 1
        }
        let morning = session(at: december(24, 7)), evening = session(at: december(24, 22))
        #expect(!isComplete(session(at: december(24, 7), duration: 59), evening))
        #expect(!isComplete(morning, session(at: december(24, 22), duration: 59)))
        #expect(isComplete(session(at: december(24, 7), duration: 30), session(at: december(24, 7, 5), duration: 30), evening))
        #expect(!isComplete(session(at: nil), evening))
    }

    /// In Vienna the clock goes from 2:00 to 3:00 on March 29, 2026, and back from 3:00 to 2:00 on October 25.
    @Test(arguments: [(3, 29), (10, 25)])
    func countsTheDaysOfAClockChange(month: Int, day: Int) throws {
        let starts = (day - 2 ... day + 1).flatMap { day in
            [4, 22].map { calendar.date(from: DateComponents(year: 2026, month: month, day: day, hour: $0, minute: 10))! }
        }
        #expect(BrushingStreak(sessions: starts.map { session(at: $0) }, now: try #require(starts.last), calendar: calendar).length == 4)
    }

    /// In Santiago the clock goes from 0:00 to 1:00 on September 6, 2026, so this day starts at 1:00.
    @Test func findsTheDaysAroundAClockChangeAtMidnight() throws {
        var santiago = calendar
        santiago.timeZone = try #require(TimeZone(identifier: "America/Santiago"))
        let days = (1 ... 8).map { day in
            santiago.startOfDay(for: santiago.date(from: DateComponents(year: 2026, month: 9, day: day, hour: 12))!)
        }
        #expect((-5 ... 2).map { BrushingStreak.day($0, after: days[5], calendar: santiago) } == days)
    }
}
