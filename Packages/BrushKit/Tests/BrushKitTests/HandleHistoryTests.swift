@testable import BrushKit
import Foundation
import Testing

struct HandleHistoryTests {
    @Test func comesBackFromAFileWithTheLastingValuesAndAllSessions() throws {
        let demo = DemoBrush()
        var reading = demo.reading
        reading.apply(Data([2]), from: .handleState)
        reading.apply(Data([30, 0]), from: .elapsed)
        var history = HandleHistory()
        history.keep(reading, at: Date(timeIntervalSince1970: 1_800_000_000))
        history.add(demo.sessions, loadedAt: .now)

        let copy = try JSONDecoder().decode(HandleHistory.self, from: JSONEncoder().encode(history))
        #expect(copy == history)
        #expect(copy.reading == demo.reading)
    }

    @Test func keepsTheOldSessionsWhenTheHandleStartsAgainAtOne() {
        var history = HandleHistory()
        history.add(DemoBrush(sessionCount: 20).sessions, loadedAt: .now)
        history.add(DemoBrush(sessionCount: 2).sessions, loadedAt: .now)
        #expect(history.sessions.count == 22)
        #expect(history.newestSaved == 2)
    }

    /// Without a connection nobody knows whether the head is still off.
    @Test func keepsTheLastHeadWhenTheConnectionEndsWithoutOne() {
        var history = HandleHistory()
        history.keep(DemoBrush(ringID: 10).reading, at: .now)
        history.keep(DemoBrush(ringID: nil, battery: 9).reading, at: .now)
        #expect(history.reading.head == DemoBrush(ringID: 10).reading.head)
        #expect(!history.reading.hasNoHead)
        #expect(history.reading.battery == 9)

        history.keep(DemoBrush(ringID: 1).reading, at: .now)
        #expect(history.reading.head?.ringID == 1)
    }

    @Test func takesTheHeadOfTheNewestSessionWhenTheHandleNeverReportedOne() {
        let demo = DemoBrush(ringID: 10)
        var history = HandleHistory()
        history.add(demo.sessions, loadedAt: .now)
        history.keep(DemoBrush(ringID: nil).reading, at: .now)
        #expect(history.reading.head == demo.reading.head)
    }

    /// A handle with a head without a chip never reports one.
    @Test func remembersThatNoHeadIsOnWhenNoneIsKnown() {
        var history = HandleHistory()
        for _ in 1 ... 2 { history.keep(DemoBrush(ringID: nil).reading, at: .now) }
        #expect(history.reading.hasNoHead)
    }

    /// The handle sends the chip of a new head before its use. The values of the earlier head would be wrong for it.
    @Test func forgetsTheLastHeadWhenTheConnectionEndsRightAfterAChange() {
        var history = HandleHistory()
        history.keep(DemoBrush(ringID: 10).reading, at: .now)
        var reading = DemoBrush(ringID: nil).reading
        reading.apply(Data([1, 2, 3, 4]), from: .headChip)
        history.keep(reading, at: .now)
        #expect(history.reading.head == nil)
        #expect(!history.reading.hasNoHead)
    }
}
