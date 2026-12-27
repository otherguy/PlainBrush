@testable import BrushKit
import Foundation
import Testing

struct StoredSessionTests {
    @Test(arguments: [Captured.routine, Captured.pressure])
    func acceptsOnlyTheDataThatTheHandleSent(transfer: RecordTransfer) {
        #expect(transfer.isIntact(session: 7))
        #expect(!transfer.isIntact(session: 6))
        for index in 1 ..< transfer.pieces[0].count {
            var changed = transfer
            changed.pieces[0][index] ^= 0x10
            #expect(!changed.isIntact(session: 7))
        }
    }

    @Test func joinsARecordThatArrivesInPieces() {
        var split = Captured.routine
        let content = split.content
        split.pieces = [Data([0]) + content.prefix(5), Data([1]) + content.dropFirst(5)]
        #expect(split.isIntact(session: 7))
    }

    @Test func tellsAMissingRecordFromAnUnreadableOne() throws {
        #expect(try Captured.routine.record(ofSession: 7) == Captured.routine.content)
        #expect(try RecordTransfer(status: 1).record(ofSession: 7) == nil)
        #expect(throws: BrushError.unreadable(session: 7)) { try RecordTransfer(status: 0).record(ofSession: 7) }
        #expect(throws: BrushError.unreadable(session: 6)) { try Captured.routine.record(ofSession: 6) }
        #expect(throws: BrushError.timedOut("session 7")) { try RecordTransfer().record(ofSession: 7) }
    }

    @Test func readsASessionThatEndedEarly() throws {
        let session = try #require(StoredSession(routine: Captured.routine.content))
        #expect(session.number == 7)
        #expect(session.duration == 61)
        #expect(session.target == 120)
        #expect(session.intensity == .high)
        #expect(session.mode(on: .numbered("HX991X")) == .clean)
    }

    @Test func namesTheModesOfTheHandle() throws {
        let model = BrushModel.numbered("HX991X")
        #expect(try #require(StoredSession(routine: Captured.whitePlus)).mode(on: model) == .whitePlus)
        #expect(try #require(StoredSession(routine: Captured.deepClean)).mode(on: model) == .deepCleanPlus)
    }

    @Test func prefersTheRoutineIDOnPrestige() throws {
        let longRecord = try #require(StoredSession(routine: Captured.whitePlus + Data([4, 0])))
        #expect(longRecord.mode(on: .numbered("HX999X")) == .deepCleanPlus)
        #expect(longRecord.mode(on: .numbered("HX991X")) == .whitePlus)
        #expect(try #require(StoredSession(routine: Captured.whitePlus)).mode(on: .numbered("HX999X")) == nil)
    }

    @Test func rejectsARecordThatIsTooShort() { #expect(StoredSession(routine: Captured.whitePlus.dropLast()) == nil) }

    @Test func readsTheBrushHeadOfASession() throws {
        let head = try #require(StoredSession.HeadUse(record: Captured.headRecord))
        #expect(head.kind == .white)
        #expect(head.chipID == Data(hex: "04aabbccddeeff"))
        #expect(head.useSeconds == 1472)
        #expect(head.ringID == 10)
        #expect(StoredSession.HeadUse(record: Captured.recordWithoutHead) == nil)
    }
}

struct ClockReadingTests {
    let now = Date(timeIntervalSince1970: 1_800_000_000)

    @Test func datesASessionFromAClockThatWasNeverSet() {
        let clock = ClockReading(handle: 28_000_000, device: now)
        #expect(clock.date(ofStamp: 27_999_400) == now.addingTimeInterval(-600))
    }

    @Test func datesASessionFromAClockThatIsSet() {
        let clock = ClockReading(handle: 1_800_000_000, device: now)
        #expect(clock.date(ofStamp: 1_799_990_000) == now.addingTimeInterval(-10000))
    }

    @Test func hasNoDateForASessionFromBeforeAClockChange() {
        #expect(ClockReading(handle: 1_800_000_000, device: now).date(ofStamp: 28_000_000) == nil)
        #expect(ClockReading(handle: 500, device: now).date(ofStamp: 28_000_000) == nil)
    }

    /// Brushings of 2 minutes, the newest first, and how long ago each one started, or nil without a date.
    @Test(arguments: [
        // The clock started again from 0 before the second, the third and the fourth session. A clock that was set gives the
        // date also after it started again.
        (1_800_000_000, [1_799_999_878, 13, 4, 110, 1_799_990_000], [122, nil, nil, nil, 10000]),
        (12, [1_799_999_878, 13, 4, 110, 1_799_990_000], [122, nil, nil, nil, 10000]),
        // The first session seems to end 2 s after now, and the second one 8 s after the start of the first.
        (500, [382, 270, 100], [118, nil, nil]),
        (12, [1_900_000_000], [nil])
    ] as [(Int, [Int], [TimeInterval?])])
    func datesOnlySessionsWithAKnownRunOfTheClock(handle: Int, stamps: [Int], ages: [TimeInterval?]) throws {
        var sessions = try stamps.enumerated().map { index, stamp in
            var record = Data.littleEndian(stamp, bytes: 4)
            for value in [stamps.count - index, 120, 120] { record += Data.littleEndian(value, bytes: 2) }
            return try #require(StoredSession(routine: record + [0, 2]))
        }
        sessions.setDates(with: ClockReading(handle: handle, device: now))
        #expect(sessions.map { $0.startedAt.map(now.timeIntervalSince) } == ages)
    }
}
