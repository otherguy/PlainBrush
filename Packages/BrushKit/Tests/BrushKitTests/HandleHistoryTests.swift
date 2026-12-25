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
        history.add(demo.sessions)

        let copy = try JSONDecoder().decode(HandleHistory.self, from: JSONEncoder().encode(history))
        #expect(copy == history)
        #expect(copy.reading == demo.reading)
    }

    @Test func keepsTheOldSessionsWhenTheHandleStartsAgainAtOne() {
        var history = HandleHistory()
        history.add(DemoBrush(sessionCount: 20).sessions)
        history.add(DemoBrush(sessionCount: 2).sessions)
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
}
