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
        #expect(copy.reading == demo.reading)
        #expect(copy.readAt == history.readAt)
        #expect(copy.sessions == demo.sessions)
        #expect(copy.newestSaved == demo.sessions.first?.number)
    }

    @Test func keepsTheOldSessionsWhenTheHandleStartsAgainAtOne() {
        var history = HandleHistory()
        history.add(DemoBrush(sessionCount: 20).sessions)
        history.add(DemoBrush(sessionCount: 2).sessions)
        #expect(history.sessions.count == 22)
        #expect(history.newestSaved == 2)
    }
}
