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

    /// The names of the values in the file must stay the same, or an update of the app loses the history.
    @Test func findsTheHeadInAFileThatWasSavedWithoutOne() throws {
        struct File: Encodable {
            let reading = HandleReading()
            let sessions: [StoredSession]
        }
        let demo = DemoBrush()
        let file = try JSONEncoder().encode(File(sessions: demo.sessions))
        let history = try JSONDecoder().decode(HandleHistory.self, from: file)
        #expect(history.sessions == demo.sessions)
        #expect(history.reading.head == demo.reading.head)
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
        history.keep(DemoBrush(ringID: nil).reading, at: .now)
        #expect(history.reading.head == nil)
        history.add(demo.sessions, loadedAt: .now)
        #expect(history.reading.head == demo.reading.head)
    }

    @Test func takesTheUseOfAHeadFromItsNewestSessionWhenTheHandleSentOnlyItsChip() throws {
        let demo = DemoBrush(ringID: 10)
        var history = HandleHistory()
        history.add(demo.sessions, loadedAt: .now)
        var reading = HandleReading()
        try reading.apply(#require(demo.sessions[0].head).chipID, from: .headChip)
        history.keep(reading, at: .now)
        #expect(history.reading.head == demo.reading.head)

        reading.apply(Data([1, 2, 3, 4]), from: .headChip)
        history.keep(reading, at: .now)
        #expect(history.reading.head == nil)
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
