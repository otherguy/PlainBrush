@testable import BrushKit
import Foundation
import Testing

@MainActor
struct OralBMonitorTests {
    private let id = UUID()
    private let handle = SimulatedOralB()
    private let library: Library

    init() throws {
        library = Library(file: .temporaryDirectory.appending(path: UUID().uuidString).appending(path: "Handles.json"))
        try library.add(id, of: .oralB)
    }

    /// Runs the monitor during the test. The app must write nothing to an Oral-B.
    private func run(_ test: (BrushMonitor) async throws -> Void) async throws {
        let monitor = BrushMonitor(link: handle, searchInterval: .milliseconds(200))
        let run = Task { await monitor.run(handle: id, of: .oralB, store: library.store(for: id)) }
        try await wait { monitor.status != .idle }
        try await Task.sleep(for: .milliseconds(20))
        try await test(monitor)
        run.cancel()
        await run.value
        #expect(handle.writes == 0)
        #expect(!handle.isConnected)
    }

    private var sessions: [StoredSession] { library[id]?.history.sessions ?? [] }

    @Test func showsTheTimerWithoutAConnection() async throws {
        try await run { monitor in
            #expect(monitor.status == .searching)
            for _ in 0 ..< 10 {
                for frame in CapturedOralB.complete.dropLast() {
                    handle.send(frame)
                    #expect(monitor.status == .connected)
                    #expect(monitor.reading.isBrushing)
                }
                try await Task.sleep(for: .milliseconds(40))
            }
            #expect(handle.connections == 0)
        }
    }

    @Test func readsTheHandleOnceWhenItIsIdle() async throws {
        try await run { monitor in
            // The user looks through the modes, so a brushing can start at any moment.
            handle.send(CapturedOralB.iO9)
            try await Task.sleep(for: .milliseconds(60))
            #expect(handle.connections == 0)

            handle.send(CapturedOralB.idle)
            try await wait { sessions.count == 1 && !handle.isConnected }
            #expect(monitor.status == .connected)
            #expect(monitor.reading.battery == 86)
            #expect(monitor.reading.head?.sessionsLeft == 168)
            #expect(sessions.first?.duration == 130)
            #expect(sessions.first?.startedAt != nil)
            #expect(library[id]?.serialNumber == "b00203040506")
            #expect(library[id]?.history.reading.battery == 86)
            for _ in 0 ..< 10 {
                handle.send(CapturedOralB.idle)
                try await Task.sleep(for: .milliseconds(20))
            }
            #expect(handle.connections == 1)
        }
    }

    /// The handle can change its last session for a while, for example when the user goes on after a pause.
    @Test func takesTheLastFormOfASession() async throws {
        handle.values[.oralBSession] = CapturedOralB.session(number: 13, seconds: 46)
        try await run { _ in
            CapturedOralB.endedEarly.forEach(handle.send)
            try await wait { sessions.first?.duration == 46 }
            try library.markSavedToHealth(#require(library[id]))
            #expect(library[id]?.sessionsForHealth.isEmpty == true)

            handle.values[.oralBSession] = CapturedOralB.session(number: 13, seconds: 50)
            try await wait {
                handle.send(CapturedOralB.endedEarly.last!)
                return sessions.first?.duration == 50
            }
            #expect(sessions.count == 1)
            #expect(library[id]?.sessionsForHealth.count == 1)
        }
    }

    @Test func keepsASessionThatDidNotChange() async throws {
        for isFirst in [true, false] {
            try await run { _ in
                let visits = handle.disconnects
                handle.send("0836520432000000000100")
                try await wait { handle.disconnects > visits }
                if isFirst { try library.markSavedToHealth(#require(library[id])) }
            }
        }
        #expect(sessions.count == 1)
        #expect(library[id]?.sessionsForHealth.isEmpty == true)
    }

    /// Nobody has set the clock of this handle, so its session has no date.
    @Test func datesASessionThatTheMonitorFollowed() async throws {
        handle.values[.oralBClock] = Data(count: 4)
        handle.values[.oralBSession] = CapturedOralB.session(seconds: 51)
        try await run { _ in
            CapturedOralB.endedEarly.forEach(handle.send)
            // The first visit can still get a session from before the brushing.
            try await wait { sessions.count == 1 }
            #expect(sessions.first?.startedAt == nil)
            try await wait {
                handle.send(CapturedOralB.endedEarly.last!)
                return sessions.first?.startedAt != nil
            }
            let start = try #require(sessions.first?.startedAt)
            #expect(abs(start.timeIntervalSinceNow + 51) < 10)
        }
    }

    /// The handle stores a session some time after the brushing, and most brushings have about the same length.
    @Test func givesTheDateOfABrushingOnlyToItsOwnSession() async throws {
        handle.values[.oralBClock] = Data(count: 4)
        handle.values[.oralBSession] = CapturedOralB.session(number: 12, seconds: 55)
        try await run { _ in
            handle.send(CapturedOralB.idle)
            try await wait { handle.disconnects == 1 }
            CapturedOralB.endedEarly.forEach(handle.send)
            try await wait { handle.disconnects == 2 }
            #expect(sessions.map(\.startedAt) == [nil])

            handle.values[.oralBSession] = CapturedOralB.session(number: 13, seconds: 51)
            try await wait {
                handle.send(CapturedOralB.endedEarly.last!)
                return sessions.count == 2
            }
            #expect(sessions.map { $0.startedAt == nil } == [false, true])
        }
    }

    /// The user can brush where the app does not hear the handle.
    @Test func givesTheDateOfAnEarlierBrushingToNoSession() async throws {
        handle.values[.oralBClock] = Data(count: 4)
        handle.values[.oralBSession] = CapturedOralB.session(number: 12)
        try await run { monitor in
            handle.send(CapturedOralB.idle)
            try await wait { handle.disconnects == 1 }
            CapturedOralB.endedEarly.dropLast().forEach(handle.send)
            try await wait { monitor.status == .searching }

            handle.values[.oralBSession] = CapturedOralB.session(number: 14, seconds: 51)
            handle.send(CapturedOralB.idle)
            try await wait { sessions.count == 2 }
            #expect(sessions.first?.startedAt == nil)
        }
    }

    /// The handle has not stored the new brushing yet, so its last session is one that the app did not hear.
    @Test func givesTheDateOfANewBrushingToNoEarlierSession() async throws {
        handle.values[.oralBClock] = Data(count: 4)
        handle.values[.oralBSession] = CapturedOralB.session(number: 12)
        try await run { monitor in
            handle.send(CapturedOralB.idle)
            try await wait { handle.disconnects == 1 }
            try await wait { monitor.status == .searching }

            handle.values[.oralBSession] = CapturedOralB.session(number: 13, seconds: 51)
            CapturedOralB.endedEarly.forEach(handle.send)
            try await wait { sessions.count == 2 }
            #expect(sessions.first?.startedAt == nil)
        }
    }

    /// The handle can fall asleep before a later visit, and the next brushing replaces its last session.
    @Test func triesAgainSoonAfterAFailedVisit() async throws {
        handle.isSilent = true
        try await run { _ in
            handle.send(CapturedOralB.idle)
            try await wait { handle.disconnects == 1 }
            handle.isSilent = false
            let failure = ContinuousClock.now
            try await wait {
                handle.send(CapturedOralB.idle)
                return sessions.count == 1
            }
            #expect(failure.duration(to: .now) < .milliseconds(1500))
        }
    }

    /// The library knows a handle by its address when iOS gives it another identifier.
    @Test func savesNoSessionOfAHandleWithoutAnAddress() async throws {
        handle.values[.oralBAddress] = nil
        try await run { _ in
            handle.send(CapturedOralB.idle)
            try await wait { handle.disconnects == 1 }
            #expect(sessions.isEmpty)
        }
    }

    @Test func givesTheDateOfNoOtherBrushingToASession() async throws {
        handle.values[.oralBClock] = Data(count: 4)
        try await run { _ in
            CapturedOralB.endedEarly.forEach(handle.send)
            try await wait { sessions.count == 1 }
            #expect(sessions.first?.startedAt == nil)
        }
    }

    /// The handle ends a connection when the motor starts, and it can take a while until it accepts one.
    @Test func endsAVisitWhenTheBrushingStarts() async throws {
        handle.connectionDelay = .seconds(60)
        try await run { monitor in
            handle.send(CapturedOralB.idle)
            try await wait { handle.connections == 1 }
            handle.send(CapturedOralB.brushing)
            #expect(monitor.reading.isBrushing)
            try await Task.sleep(for: .milliseconds(50))
            #expect(handle.disconnects == 1)
        }
    }

    /// Broadcasts can stay away for a while during a brushing.
    @Test func letsTheTimerGoOnForAWhileWithoutBroadcasts() async throws {
        try await run { monitor in
            handle.send("0836520332000a00010104")
            try await wait { monitor.reading.elapsed == 11 }
            #expect(monitor.status == .connected)
            try await wait { monitor.status == .searching }
            #expect(!monitor.reading.isBrushing)
        }
    }

    @Test func showsTheLastValuesDuringABrushingAfterTheNextStart() async throws {
        try await run { _ in
            handle.send(CapturedOralB.idle)
            try await wait { sessions.count == 1 }
        }
        try await run { monitor in
            handle.send(CapturedOralB.brushing)
            #expect(monitor.reading.battery == 86)
            #expect(monitor.reading.head != nil)
        }
    }

    @Test func listensAgainWhenTheHandleDoesNotAnswer() async throws {
        handle.isSilent = true
        try await run { monitor in
            handle.send(CapturedOralB.idle)
            try await wait { handle.disconnects == 1 }
            try await Task.sleep(for: .milliseconds(50))
            handle.send(CapturedOralB.brushing)
            #expect(monitor.reading.isBrushing)
        }
    }

    @Test func tellsWhenBluetoothIsOff() async throws {
        try await run { monitor in
            handle.isBluetoothOff = true
            try await wait { monitor.status == .bluetoothOff }
        }
    }

    @Test func offersTheColorsOfTheSeries() async throws {
        #expect(library[id]?.colors == BrushModel.Family.otherIO.colors)
        try await run { _ in
            handle.send("0836520232000000001000")
            #expect(library[id]?.colors == BrushModel.Family.io10.colors)
        }
    }
}
