@testable import BrushKit
import Foundation
import Testing

struct HandleReadingTests {
    /// The handle reports a full segment count at 20, 40 and 60 s of a 120 s routine.
    @Test(arguments: [(0, 1), (19, 1), (20, 2), (40, 3), (60, 4), (119, 6), (125, 6)])
    func countsSegmentsLikeTheHandle(elapsed: Int, segment: Int) {
        var reading = HandleReading.diamondClean9000([.mode: "00", .target: "7800"])
        reading.apply(.littleEndian(elapsed, bytes: 2), from: .elapsed)
        #expect(reading.segment == segment)
    }

    @Test func countsMoreSegmentsInModesThatRepeatTeeth() {
        let reading = HandleReading.diamondClean9000([.mode: "01", .target: "a000", .elapsed: "7800"])
        #expect(reading.mode == .whitePlus)
        #expect(reading.segmentCount == 8)
        #expect(reading.segment == 7)
    }

    /// The handle always gives 120 s for Deep Clean+. Its parts take 20 s in a routine of 120 s, and 30 s in one of 180 s.
    @Test(arguments: [(20, 0, 120), (39, 1, 120), (119, 5, 120), (21, 0, 180), (45, 1, 180), (133, 4, 180)])
    func findsTheLengthOfDeepCleanInItsParts(elapsed: Int, part: Int, length: Int) {
        var reading = HandleReading.diamondClean9000([.mode: "03", .target: "7800"])
        reading.apply(.littleEndian(elapsed, bytes: 2), from: .elapsed)
        reading.apply(.littleEndian(part, bytes: 1), from: .part)
        #expect(reading.length == length)
    }

    @Test func keepsTheLengthOfDeepCleanUntilTheEndOfTheRoutine() {
        var reading = HandleReading.diamondClean9000([.mode: "03", .target: "7800", .part: "00", .elapsed: "1900"])
        #expect(reading.length == 180)
        // At 35 s, both lengths are in part 1.
        reading.apply(.littleEndian(35, bytes: 2), from: .elapsed)
        reading.apply(Data(hex: "01"), from: .part)
        #expect(reading.length == 180)
        #expect(reading.segment == 2)
        reading.apply(Data(hex: "00"), from: .routineState)
        reading.apply(Data(hex: "0000"), from: .elapsed)
        #expect(reading.length == 120)
    }

    /// The handle can shorten the routine after a connection. At 40 s, a routine of 180 s would still be in part 1.
    @Test func findsThatTheHandleShortensDeepClean() {
        var reading = HandleReading.diamondClean9000([.mode: "03", .target: "7800", .part: "00", .elapsed: "1900"])
        #expect(reading.length == 180)
        reading.apply(.littleEndian(40, bytes: 2), from: .elapsed)
        reading.apply(Data(hex: "02"), from: .part)
        #expect(reading.length == 120)
    }

    @Test func usesTheTargetWhenTheHandleSendsNoPartsOrHasAnotherMode() {
        #expect(HandleReading.diamondClean9000([.mode: "03", .target: "7800", .elapsed: "6400"]).length == 120)
        #expect(HandleReading.diamondClean9000([.mode: "00", .target: "7800", .part: "00", .elapsed: "6400"]).length == 120)
    }

    @Test func showsPressureOnlyWhileTheMotorRuns() {
        var reading = HandleReading.diamondClean9000([.handleState: "02"])
        reading.apply(Data(hex: "010007002c0102"), from: .sensorData)
        #expect(reading.pressure == Pressure(value: 300, isTooHigh: true))
        reading.apply(Data(hex: "02000800801f"), from: .sensorData)
        #expect(reading.pressure?.value == 300)
        reading.apply(Data(hex: "01"), from: .handleState)
        #expect(reading.pressure == nil)
        reading.apply(Data(hex: "010009002c0102"), from: .sensorData)
        #expect(reading.pressure == nil)
    }

    @Test func calculatesTheWearOfAHead() throws {
        let head = try #require(HandleReading.diamondClean9000([
            .headChip: "04aabbccddeeff", .headKind: "01", .headRing: "0a00", .headLimit: "60540000", .headUse: "f7050000"
        ]).head)
        #expect(head.sessionsLeft == 167)
        #expect(head.sessionLimit == 180)
        #expect((head.wear * 100).rounded() == 7)
        #expect(head.product == HeadProduct(.optimalWhite, black: true))
    }

    @Test func hasNoHeadWhenTheChipIsAllZeros() {
        #expect(HandleReading.diamondClean9000([.headChip: "00000000000000"]).head == nil)
    }

    @Test func waitsForTheValuesOfANewHead() throws {
        var reading = HandleReading.diamondClean9000([
            .headChip: "04aabbccddeeff", .headKind: "01", .headRing: "0a00", .headLimit: "60540000", .headUse: "f7050000"
        ])
        reading.apply(Data(hex: "04aabbccddeeff"), from: .headChip)
        #expect(reading.head?.useSeconds == 1527)
        reading.apply(Data(hex: "04112233445566"), from: .headChip)
        #expect(reading.head == nil)
        reading.apply(Data(hex: "60540000"), from: .headLimit)
        reading.apply(Data(hex: "00000000"), from: .headUse)
        let head = try #require(reading.head)
        #expect(head.sessionsLeft == 180)
        #expect(head.kind == nil)
    }

    /// A paused routine is stored about 30 s later, with the clock that the handle had at its start.
    @Test(arguments: [("00", true), ("01", false), ("02", false), ("03", false), ("04", true)])
    func knowsWhenAllSessionsAreStored(routineState: String, isStored: Bool) {
        #expect(HandleReading.diamondClean9000([.handleState: "01", .routineState: routineState]).hasStoredAllSessions == isStored)
        #expect(!HandleReading.diamondClean9000([.handleState: "02", .routineState: routineState]).hasStoredAllSessions)
        #expect(!HandleReading.diamondClean9000([.handleState: "01"]).hasStoredAllSessions)
    }

    /// The messages that the handle sent within 0.1 s at the end of a routine, and after a pause that got no second start.
    @Test func remembersACompleteRoutineUntilTheNextOne() {
        var reading = HandleReading.diamondClean9000([.handleState: "02", .routineState: "01"])
        #expect(!reading.hasCompletedRoutine)
        let end: [(CharacteristicID, String)] = [
            (.routineState, "03"), (.routineState, "00"), (.elapsed, "0000"), (.handleState, "01")
        ]
        for (id, value) in end {
            reading.apply(Data(hex: value), from: id)
            #expect(reading.hasCompletedRoutine)
        }
        for routineState in ["01", "02", "04", "00"] {
            reading.apply(Data(hex: routineState), from: .routineState)
            #expect(!reading.hasCompletedRoutine)
        }
    }

    @Test func forgetsACompleteRoutineAtTheEndOfTheConnection() {
        var reading = HandleReading.diamondClean9000([.routineState: "03"])
        reading.endConnection()
        #expect(!reading.hasCompletedRoutine)
    }

    @Test func aWornOutHeadHasNoSessionsLeft() throws {
        let head = try #require(BrushHead(
            chipID: Data([1]), kind: .clean, ringID: 1, useSeconds: 30000, limitSeconds: 21600
        ))
        #expect(head.sessionsLeft == 0)
        #expect(head.wear == 1)
    }

    @Test func readsTheModeFromTheRoutineIDOnPrestige() {
        #expect(HandleReading.model("HX999X", [.mode: "00", .routineIDs: "04"]).mode == .deepCleanPlus)
        #expect(HandleReading.model("HX999X", [.mode: "00"]).mode == nil)
        #expect(HandleReading.diamondClean9000([.mode: "03", .routineIDs: "00010204"]).mode == .deepCleanPlus)
    }

    @Test(arguments: [
        ("HX991X", BrushModel.Family.diamondClean9000), ("HX992X", .diamondCleanSmart), ("HX995X", .diamondCleanSmart),
        ("HX999X", .prestige), ("HX9996", .prestige), ("HX960X", .expertClean), ("HX962X", .expertClean),
        ("HX97XX", .expertClean), ("HX9120", .other), ("HX6340   ", .kids), ("HX0000", .other)
    ])
    func findsTheFamilyOfAModel(number: String, family: BrushModel.Family) {
        #expect(HandleReading.model(number).model?.family == family)
    }

    @Test(arguments: [(0, 1), (29, 1), (30, 2), (60, 3), (119, 4), (125, 4)])
    func countsFourSegmentsOnAKidsHandle(elapsed: Int, segment: Int) {
        var reading = HandleReading.model("HX6340   ", [.mode: "00", .target: "7800"])
        reading.apply(.littleEndian(elapsed, bytes: 2), from: .elapsed)
        #expect(reading.segmentCount == 4)
        #expect(reading.segment == segment)
        #expect(reading.mode == nil)
    }

    @Test func keepsWorkingWithAnUnknownModel() {
        let reading = HandleReading.model("HX0000", [.mode: "09", .battery: "50"])
        #expect(reading.model?.family == .other)
        #expect(reading.mode == nil)
        #expect(reading.battery == 80)
    }
}

#if canImport(CoreBluetooth)
@MainActor
struct BrushLinkTests {
    @Test(arguments: [CharacteristicID.routineIDs, .intensity, .handleState, .routineState, "4420"])
    func refusesToWriteValuesThatChangeTheHandle(id: CharacteristicID) async {
        await #expect(throws: BrushError.notWritable(id)) { try await BrushLink().write(Data([0]), to: id) }
    }
}
#endif
