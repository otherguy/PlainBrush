@testable import BrushKit
import Foundation
import Testing

struct OralBTests {
    private func reading(after frames: [String]) throws -> HandleReading {
        try frames.reduce(into: HandleReading()) { reading, frame in
            try reading.apply(#require(OralBBroadcast(Broadcast(oralB: frame).manufacturerData), "\(frame)"))
        }
    }

    // MARK: Broadcasts

    @Test(arguments: [
        (CapturedOralB.iO9, "iO 9", BrushModel.Family.io9), ("0836520232000000001000", "iO 10", .io10),
        (CapturedOralB.endedEarly[0], "iO 6", .otherIO), ("09a6010232000000007700", "iO", .otherIO)
    ])
    func knowsTheSeries(frame: String, number: String, family: BrushModel.Family) throws {
        let reading = try reading(after: [frame])
        #expect(reading.modelNumber == number)
        #expect(reading.model?.family == family)
        #expect(reading.model?.brand == .oralB)
    }

    /// An iO 9 with protocol 6, a Genius X, a charger, a model that is not an iO, another company, and data that is too short.
    @Test(arguments: [
        "dc0006326b0872000000070004", "dc0003700102000000000000", "dc0008a2000304010102030405060088", "dc000870520832000005000100",
        "4c000836520832000005000100", "dc000836520332", ""
    ])
    func ignoresOtherData(hex: String) {
        #expect(OralBBroadcast(Data(hex: hex)) == nil)
    }

    @Test func followsARoutineThatEndsEarly() throws {
        let frames = CapturedOralB.endedEarly
        #expect(try !reading(after: [frames[0]]).isBrushing)

        let running = try reading(after: Array(frames[...3]))
        #expect(running.isBrushing)
        #expect(running.elapsed == 9)
        #expect(running.mode == .intense)
        #expect(running.pressure == nil)

        let paused = try reading(after: Array(frames[...6]))
        #expect(!paused.isBrushing)
        #expect(paused.routineState == .paused)
        #expect(paused.pressure == nil)

        let ended = try reading(after: frames)
        #expect(!ended.isBrushing)
        #expect(!ended.hasCompletedRoutine)
        #expect(ended.elapsed == 51)
    }

    @Test func followsACompleteRoutine() throws {
        let frames = CapturedOralB.complete
        #expect(try reading(after: Array(frames.dropLast(3))).pressure?.isTooHigh == true)
        #expect(try !reading(after: Array(frames.dropLast())).hasCompletedRoutine)
        // The result stays on the handle until it sleeps, and a pause after two minutes is an end too.
        for last in [try #require(frames.last), "0836520932022d00070404"] {
            #expect(try reading(after: frames.dropLast() + [last, last]).hasCompletedRoutine)
        }
        #expect(try !reading(after: frames + ["0836520332000100010404"]).hasCompletedRoutine)
        // The app was not open during the routine.
        #expect(try !reading(after: [try #require(frames.last)]).hasCompletedRoutine)
    }

    /// The handle names the last part with a 7. The app counts the parts by the time, as it does for a Sonicare.
    @Test(arguments: [CapturedOralB.endedEarly, CapturedOralB.complete])
    func countsTheSamePartsAsTheHandle(frames: [String]) throws {
        for frame in frames where frame.dropFirst(6).hasPrefix("03") {
            let part = Data(hex: frame)[8] & 7, reading = try reading(after: [frame])
            #expect(reading.segmentCount == 4)
            #expect(reading.segment == (part == 7 ? 4 : Int(part)), "\(frame)")
        }
    }

    @Test func countsTheSixPartsOfAnIO10() throws {
        let reading = try reading(after: ["0836520332012800071006"])
        #expect(reading.segmentCount == 6)
        #expect(reading.segment == 6)
    }

    /// An iPhone draws one arc for each part.
    @Test func ignoresAnImpossibleNumberOfParts() throws {
        #expect(try reading(after: ["08365203320128000700ff"]).segmentCount == 4)
    }

    /// The settings of the handle and a mode of a later firmware.
    @Test(arguments: ["08", "0f"])
    func keepsTheModeWhenTheHandleShowsNone(number: String) throws {
        #expect(try reading(after: ["0836520332000502010404", "08365206320005\(number)010404"]).mode == .gumCare)
        #expect(try reading(after: ["08365206320005\(number)010404"]).mode == nil)
    }

    // MARK: Values

    @Test func readsTheValuesOfARealHandle() throws {
        let reading = HandleReading.model("iO 6", [
            .oralBBattery: "56631e050fe8ff1556e8f2030098bc170002", .oralBHead: "005600ef4e00000000",
            .oralBAddress: "0605040302b0"
        ])
        #expect(reading.battery == 86)
        #expect(reading.serialNumber == "b00203040506")
        let head = try #require(reading.head)
        #expect(head.sessionsLeft == 168)
        #expect(head.sessionLimit == 180)
        #expect(!head.isWornOutSoon)
        #expect(!head.isUnknown)
    }

    @Test(arguments: [("141414141414ffff", 6, 120), ("2d002d002d002d000000000000000000", 4, 180), ("ffffffffffffffff", 4, 120)])
    func readsTheTimeOfEachPart(value: String, parts: Int, seconds: Int) throws {
        var reading = try reading(after: [CapturedOralB.iO9])
        reading.apply(Data(hex: value), from: .oralBParts)
        #expect(reading.segmentCount == parts)
        #expect(reading.length == seconds)
    }

    /// The reminder counts days and brushing time, and ends with the first that runs out.
    @Test func warnsWhenTheDaysOfTheHeadRunOut() throws {
        let head = try #require(HandleReading.model("iO 9", [.oralBHead: "000a00ef4e00000000"]).head)
        #expect(head.sessionsLeft == 168)
        #expect(head.isWornOutSoon)
        #expect(head.timeLeft(after: []) == DateComponents(day: 10))
        let due = try #require(HandleReading.model("iO 9", [.oralBHead: "000000ef4e00000000"]).head)
        #expect(due.isWornOutSoon)
        #expect(due.timeLeft(after: []) == nil)
    }

    /// Off, and an interval without a known meaning.
    @Test(arguments: ["ff5600ef4e00000000", "fe5600ef4e00000000", "00ffffffff00000000", ""])
    func hasNoHeadWithoutAReminder(value: String) {
        let reading = HandleReading.model("iO 9", [.oralBHead: value])
        #expect(reading.head == nil)
        #expect(!reading.hasNoHead)
        #expect(reading.hasNoHeadReminder)
    }

    /// The handle gives no chip with a session, so the wear of the head comes from the newest ones.
    @Test func countsOnlyTheSessionsThatFitInTheUseOfTheHead() throws {
        // 21,600 s less 21,300 s are 300 s of use.
        let head = try #require(HandleReading.model("iO 9", [.oralBHead: "00560034530000"]).head)
        let clock = ClockReading(oralB: Data(count: 4), at: .now)
        let sessions = try [4, 3, 2, 1].map {
            try #require(StoredSession(oralB: CapturedOralB.session(number: $0), clock: clock))
        }
        #expect(head.sessions(outOf: sessions).map(\.number) == [4, 3])
    }

    @Test func forgetsTheHeadWhenTheUserTurnsTheReminderOff() {
        var history = HandleHistory()
        history.keep(.model("iO 9", [.oralBHead: "005600ef4e00000000"]), at: .now)
        history.keep(.model("iO 9"), at: .now)
        #expect(history.reading.head != nil)
        history.keep(.model("iO 9", [.oralBHead: "ff5600ef4e00000000"]), at: .now)
        #expect(history.reading.head == nil)
    }

    // MARK: Sessions

    @Test func readsTheLastSession() throws {
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        // The clock of the handle is 60 s behind, and it starts in the year 2000.
        let clock = ClockReading(oralB: .littleEndian(853_315_140, bytes: 4), at: now)
        let session = try #require(StoredSession(oralB: CapturedOralB.session(start: 853_315_000, tooHigh: 45), clock: clock))
        #expect(session.number == 12)
        #expect(session.duration == 130)
        #expect(session.target == 120)
        #expect(session.pressureSeconds == 4.5)
        #expect(session.mode(on: .numbered("iO 9")) == .sensitive)
        #expect(session.startedAt == now.addingTimeInterval(-140))
        #expect(session.utcOffset != nil)
    }

    /// Empty memory in all known forms, and data with another layout.
    @Test(arguments: [
        String(repeating: "44", count: 23), String(repeating: "ff", count: 21), String(repeating: "00", count: 21), "7f2459", "",
        "0011223344556677889900112233445566778899aa"
    ])
    func findsNoSession(record: String) {
        #expect(StoredSession(oralB: Data(hex: record), clock: ClockReading(oralB: Data(count: 4), at: .now)) == nil)
    }
}
