@testable import BrushKit
import Foundation
import Observation
import Testing

@MainActor
struct BrushMonitorTests {
    /// The saved sessions. A session without a date stays without one, because nothing reads it again.
    @MainActor
    private final class Store {
        var sessions: [StoredSession] = []
        var newestSaved: Int?

        var closures: BrushMonitor.Store {
            .init(newestSaved: { _ in self.newestSaved }, save: { sessions in
                self.sessions += sessions
                self.newestSaved = sessions.first?.number ?? self.newestSaved
            }, keep: { _ in })
        }

        /// True when each of these sessions, and no other, is saved once and with a date.
        func hasDates(for numbers: ClosedRange<Int>) -> Bool {
            sessions.map(\.number).sorted() == Array(numbers) && sessions.allSatisfy { $0.startedAt != nil && $0.utcOffset != nil }
        }
    }

    private let store = Store()

    /// Runs the monitor until the condition is true, for ten seconds at most, and then a moment longer.
    private func connect(
        to handle: SimulatedHandle, searchInterval: Duration = .milliseconds(200), until isDone: () -> Bool,
        during script: () async throws -> Void = {}
    ) async throws {
        let monitor = BrushMonitor(link: handle, searchInterval: searchInterval)
        let run = Task { await monitor.run(handle: nil, store: store.closures) }
        while monitor.status != .connected { try await Task.sleep(for: .milliseconds(1)) }
        try await script()
        try await wait(until: isDone)
        try await Task.sleep(for: .milliseconds(50))
        run.cancel()
        await run.value
    }

    private func wait(until isDone: () -> Bool) async throws {
        let deadline = ContinuousClock.now + .seconds(10)
        while !isDone(), ContinuousClock.now < deadline { try await Task.sleep(for: .milliseconds(1)) }
        #expect(isDone(), "This did not happen within ten seconds.")
    }

    @Test func loadsAllSessionsAndThenSetsTheClockOnce() async throws {
        let handle = SimulatedHandle(sessions: 3)
        try await connect(to: handle, until: { handle.clockWrites > 0 })
        #expect(store.hasDates(for: 1 ... 3))
        #expect(handle.clockWrites == 1)
        try await connect(to: handle, until: { true })
        #expect(store.hasDates(for: 1 ... 3))
        #expect(handle.clockWrites == 1)
    }

    @Test(arguments: [RoutineState.idle, .paused])
    func datesASessionThatIsStoredDuringTheLoad(routine: RoutineState) async throws {
        let handle = SimulatedHandle(sessions: 7, routine: routine)
        handle.onRequest = { count in
            guard count == 12 else { return }
            if routine == .paused { handle.endRoutine() }
            handle.storeSession()
        }
        try await connect(to: handle, until: { store.sessions.count == 8 && handle.clockWrites > 0 })
        #expect(store.hasDates(for: 1 ... 8))
        #expect(handle.clockWrites == 1)
    }

    @Test func datesASessionThatIsStoredAfterALoadInWhichThePauseEnded() async throws {
        let handle = SimulatedHandle(sessions: 7, routine: .paused)
        handle.onRequest = { if $0 == 12 { handle.endRoutine() } }
        try await connect(to: handle, until: { store.sessions.count == 8 && handle.clockWrites > 0 }, during: {
            try await wait { store.sessions.count == 7 }
            try await Task.sleep(for: .milliseconds(20))
            handle.storeSession()
        })
        #expect(store.hasDates(for: 1 ... 8))
        #expect(handle.clockWrites == 1)
    }

    @Test func datesASessionThatTheHandleListsShortlyAfterTheRoutine() async throws {
        let handle = SimulatedHandle(sessions: 3, state: .running, routine: .running)
        store.newestSaved = 3
        try await connect(to: handle, until: { store.newestSaved == 4 && handle.clockWrites > 0 }, during: {
            handle.completeRoutine()
            try await Task.sleep(for: .milliseconds(40))
            handle.storeSession()
        })
        #expect(store.hasDates(for: 4 ... 4))
        #expect(handle.clockWrites == 1)
    }

    @Test func leavesTheClockWhenABrushingStartsAfterTheLoad() async throws {
        let handle = SimulatedHandle(sessions: 1)
        try await connect(to: handle, searchInterval: .seconds(5), until: { store.sessions.count == 2 }, during: {
            try await wait { store.sessions.count == 1 }
            handle.startMotor()
            let start = ContinuousClock.now
            try await wait { handle.isStreaming }
            #expect(ContinuousClock.now - start < .seconds(4))
            #expect(handle.clockWrites == 0)
            handle.storeSession()
            handle.completeRoutine()
        })
        #expect(store.hasDates(for: 1 ... 2))
    }

    @Test func connectsAgainSoonWhenTheConnectionDropsAfterTheLoad() async throws {
        let handle = SimulatedHandle(sessions: 1)
        try await connect(to: handle, searchInterval: .seconds(5), until: { handle.isConnected }, during: {
            try await wait { store.sessions.count == 1 }
            handle.disconnect()
            let start = ContinuousClock.now
            try await wait { handle.isConnected }
            #expect(ContinuousClock.now - start < .seconds(4))
        })
    }

    @Test func stopsTheLoadWhenABrushingStarts() async throws {
        let handle = SimulatedHandle(sessions: 7)
        handle.onRequest = { if $0 == 5 { handle.startMotor() } }
        try await connect(to: handle, until: { store.sessions.count == 7 }, during: {
            try await wait { handle.isStreaming }
            #expect(handle.requests < 9)
            #expect(store.sessions.isEmpty)
            handle.completeRoutine()
        })
        #expect(store.hasDates(for: 1 ... 7))
    }

    @Test func loadsASessionAgainWhenTheConnectionDropsDuringItsLastRecord() async throws {
        let handle = SimulatedHandle(sessions: 1)
        handle.onRequest = { if $0 == 3 { handle.disconnect() } }
        try await connect(to: handle, until: { !store.sessions.isEmpty })
        #expect(store.hasDates(for: 1 ... 1))
        #expect(store.sessions.first?.pressureSeconds == 0)
    }

    @Test func loadsTheSessionsOnceAfterTheMemoryOfTheHandleWasReset() async throws {
        let handle = SimulatedHandle(sessions: 3)
        store.newestSaved = 50
        try await connect(to: handle, until: { handle.clockWrites > 0 })
        let requests = handle.requests
        try await connect(to: handle, until: { true })
        #expect(store.hasDates(for: 1 ... 3))
        #expect(handle.requests == requests)
    }

    @Test func doesNotSaveSessionsForTheHandleOfTheLastConnection() async throws {
        let handle = SimulatedHandle(sessions: 3)
        try await connect(to: handle, until: { true }, during: {
            try await wait { store.sessions.count == 3 }
            handle.refused = [.serialNumber]
            handle.storeSession()
            handle.disconnect()
            // The third read is the one after the load.
            let reads = handle.reads[.newestSession, default: 0]
            try await wait { handle.reads[.newestSession, default: 0] == reads + 3 }
        })
        #expect(store.hasDates(for: 1 ... 3))
    }

    @Test func datesTheNewestSessionWhenItIsReadableLater() async throws {
        let handle = SimulatedHandle(sessions: 4)
        handle.damaged = [4]
        try await connect(to: handle, until: { store.sessions.count == 3 })
        handle.damaged = []
        try await connect(to: handle, until: { store.sessions.count == 4 })
        #expect(store.hasDates(for: 1 ... 4))
    }

    @Test func loadsTheOldSessionsAfterABrushingThatIsTooShortToStore() async throws {
        let handle = SimulatedHandle(sessions: 5, state: .running, routine: .running)
        try await connect(to: handle, until: { handle.clockWrites > 0 }, during: {
            handle.stopMotor()
            try await Task.sleep(for: .milliseconds(20))
            handle.endRoutine()
        })
        #expect(store.hasDates(for: 1 ... 5))
        #expect(handle.clockWrites == 1)
    }

    /// It is not known what a running handle does with this write.
    @Test func selectsTheRecordsOfTheSessionsOnlyAfterTheBrushing() async throws {
        let handle = SimulatedHandle(sessions: 5, state: .running, routine: .running)
        handle.select(.pressure)
        try await connect(to: handle, until: { store.sessions.count == 5 }, during: {
            try await wait { handle.isStreaming }
            handle.stopMotor()
            handle.startMotor()
            try await wait { !handle.isStreaming }
            try await wait { handle.isStreaming }
            #expect(handle.selectedType == .pressure)
            handle.stopMotor()
        })
        #expect(store.hasDates(for: 1 ... 5))
    }

    @Test func findsASessionThatTheHandleStoresAfterAPauseWithoutAReport() async throws {
        let handle = SimulatedHandle(sessions: 5, routine: .paused)
        try await connect(to: handle, until: { handle.clockWrites > 0 }, during: {
            try await wait { store.sessions.count == 5 }
            handle.endRoutine()
            handle.storeSession()
        })
        #expect(store.hasDates(for: 1 ... 6))
        #expect(handle.clockWrites == 1)
    }

    @Test func leavesTheClockWhenTheStateOfTheRoutineIsNotKnown() async throws {
        let handle = SimulatedHandle(sessions: 3, routine: .paused)
        handle.refused = [.routineState]
        try await connect(to: handle, until: { store.sessions.count == 3 })
        #expect(store.hasDates(for: 1 ... 3))
        #expect(handle.clockWrites == 0)
    }

    @Test func followsEachChangeAtTheHandle() async throws {
        let handle = SimulatedHandle(sessions: 1), monitor = BrushMonitor(link: handle)
        handle.setHead(ringID: 10, use: 240)
        let run = Task { await monitor.run(handle: nil, store: nil) }
        try await wait { monitor.reading.head?.sessionsLeft == 178 }

        handle.notify(.battery, Data([19]))
        handle.notify(.intensity, Data([0]))
        handle.notify(.mode, Data([3]))
        #expect(monitor.reading.battery == 19)
        #expect(monitor.reading.intensity == .low)
        #expect(monitor.reading.mode == .deepCleanPlus)

        handle.setHead(ringID: 0, use: 0)
        #expect(monitor.reading.hasNoHead)
        #expect(monitor.reading.head == nil)
        try await Task.sleep(for: .milliseconds(50))
        #expect(monitor.reading.head == nil)

        handle.setHead(ringID: 1, use: 0)
        #expect(!monitor.reading.hasNoHead)
        try await wait { monitor.reading.head?.sessionsLeft == 180 }
        #expect(monitor.reading.head?.product?.letters == "C3")
        run.cancel()
        await run.value
    }

    @Test func showsAHeadThatIsAttachedDuringALoad() async throws {
        let handle = SimulatedHandle(sessions: 40), monitor = BrushMonitor(link: handle)
        handle.setHead(ringID: 0, use: 0)
        let store = BrushMonitor.Store(newestSaved: { _ in nil }, save: { _ in }, keep: { _ in })
        let run = Task { await monitor.run(handle: nil, store: store) }
        try await wait { monitor.loadingProgress != nil && monitor.reading.hasNoHead }

        handle.setHead(ringID: 10, use: 240)
        try await wait { monitor.reading.head?.sessionsLeft == 178 }
        #expect(monitor.loadingProgress != nil)
        run.cancel()
        await run.value
    }

    @Test func loadsAllSessionsWhenTheHandleRefusesTheirCount() async throws {
        let handle = SimulatedHandle(sessions: 3)
        handle.refused = [.sessionCount]
        try await connect(to: handle, until: { store.sessions.count == 3 })
        #expect(store.hasDates(for: 1 ... 3))
    }

    /// A handle with a full memory drops its oldest sessions, but it does not use their numbers again.
    @Test(arguments: [RecordType.routine, .pressure])
    func reachesTheFullProgressWhenTheHandleKeepsOnlyItsLastSessions(selected type: RecordType) async throws {
        let handle = SimulatedHandle(sessions: 40, kept: 5), monitor = BrushMonitor(link: handle)
        handle.select(type)
        var progress: [Double?] = []
        handle.onRequest = { _ in if progress.last != monitor.loadingProgress { progress.append(monitor.loadingProgress) } }
        let run = Task { await monitor.run(handle: nil, store: store.closures) }
        try await wait { !store.sessions.isEmpty }
        run.cancel()
        await run.value
        #expect(store.hasDates(for: 36 ... 40))
        #expect(progress == [0, 0.2, 0.4, 0.6, 0.8, 1])
        // Three records for each session, and then ten numbers without a record.
        #expect(handle.requests == 25)
    }

    /// A handle that was turned off can skip a number.
    @Test func loadsTheSessionsBeforeNumbersWithoutARecord() async throws {
        let handle = SimulatedHandle(sessions: 30)
        let skipped = Array(stride(from: 7, through: 29, by: 2))
        for number in skipped { handle.setStart(nil, of: number) }
        try await connect(to: handle, until: { !store.sessions.isEmpty })
        #expect(store.sessions.map(\.number) == (1 ... 30).reversed().filter { !skipped.contains($0) })
    }

    /// The clock of a handle that was turned off starts again from 0. Then an older session can start later on this clock than
    /// the next one, or end later than now.
    @Test(arguments: [(2, 27_990_000, [3]), (3, 27_999_980, [])])
    func givesNoDateToSessionsFromBeforeTheClockStartedAgain(session: Int, start: Int, dated: [Int]) async throws {
        let handle = SimulatedHandle(sessions: 3)
        handle.setStart(start, of: session)
        try await connect(to: handle, until: { !store.sessions.isEmpty })
        #expect(store.sessions.map(\.number) == [3, 2, 1])
        #expect(store.sessions.filter { $0.startedAt != nil }.map(\.number) == dated)
    }

    @Test func findsAHeadThatTheHandleDoesNotReportLongAfterTheConnectionStarted() async throws {
        let handle = SimulatedHandle(sessions: 1), monitor = BrushMonitor(link: handle, searchInterval: .milliseconds(5))
        handle.setHead(ringID: 0, use: 0)
        let run = Task { await monitor.run(handle: nil, store: nil) }
        // The first read and the twelve of the search for a new session.
        try await wait { handle.reads[.newestSession] == 13 }
        try await Task.sleep(for: .milliseconds(100))
        #expect(monitor.reading.hasNoHead)

        handle.setHead(ringID: 10, use: 240, isReported: false)
        try await wait { monitor.reading.head?.sessionsLeft == 178 }
        handle.setHead(ringID: 0, use: 0, isReported: false)
        try await wait { monitor.reading.hasNoHead }
        run.cancel()
        await run.value
    }

    /// Each report makes the page draw itself again, also while it scrolls.
    @Test func reportsNoChangeWhenTheHandleRepeatsItsValues() async throws {
        let handle = SimulatedHandle(sessions: 1), monitor = BrushMonitor(link: handle, searchInterval: .milliseconds(5))
        let run = Task { await monitor.run(handle: nil, store: nil) }
        handle.notify(.battery, Data([50]))
        try await wait { handle.reads[.headUse, default: 0] >= 2 && monitor.reading.battery == 50 }
        nonisolated(unsafe) var hasChanged = false
        withObservationTracking { _ = monitor.reading } onChange: { hasChanged = true }
        let reads = handle.reads[.headUse, default: 0]
        handle.notify(.battery, Data([50]))
        try await wait { handle.reads[.headUse, default: 0] >= reads + 3 }
        run.cancel()
        #expect(!hasChanged)
        await run.value
    }

    @Test func savesASessionWithoutTheRecordsThatTheHandleDoesNotSend() async throws {
        let handle = SimulatedHandle(sessions: 3)
        handle.silent = [.pressure]
        try await connect(to: handle, until: { store.sessions.count == 3 })
        #expect(store.hasDates(for: 1 ... 3))
    }

    /// The missing values are those of a public capture of an HX6340, which stores its sessions in another way.
    private static let missingOnKids: Set<CharacteristicID> = [
        .routineIDs, .routineState, .sessionCount, .recordType, .sessionControl, .sensorMask, .sensorData, .headKind, .headChip,
        .headRing, .headLimit, .headUse
    ]

    @Test func followsABrushingOnAKidsHandle() async throws {
        let handle = SimulatedHandle(sessions: 3), monitor = BrushMonitor(link: handle, searchInterval: .milliseconds(5))
        handle.missing = Self.missingOnKids
        handle.notify(.modelNumber, Data("HX6340   ".utf8))
        handle.notify(.target, .littleEndian(120, bytes: 2))
        let run = Task { await monitor.run(handle: nil, store: store.closures) }
        try await wait { monitor.status == .connected }
        handle.notify(.handleState, Data([2]))
        handle.notify(.elapsed, .littleEndian(45, bytes: 2))
        #expect(monitor.reading.isBrushing)
        #expect(monitor.reading.segment == 2)
        handle.notify(.handleState, Data([1]))
        // The end of the search for a new session.
        try await wait { handle.reads[.newestSession, default: 0] >= 13 }
        #expect(monitor.status == .connected)
        #expect(handle.requests == 0)
        #expect(handle.clockWrites == 0)
        run.cancel()
        await run.value
    }

    /// The watch connects to each handle that is awake.
    @Test func showsNoHeadOfTheHandleBefore() async throws {
        let handle = SimulatedHandle(sessions: 1), monitor = BrushMonitor(link: handle)
        handle.setHead(ringID: 10, use: 240)
        let run = Task { await monitor.run(handle: nil, store: nil) }
        try await wait { monitor.status == .connected && monitor.reading.head != nil }
        handle.missing = Self.missingOnKids
        handle.notify(.modelNumber, Data("HX6340   ".utf8))
        handle.disconnect()
        try await wait { monitor.status == .searching }
        try await wait { monitor.status == .connected }
        #expect(monitor.reading.model?.family == .kids)
        #expect(monitor.reading.head == nil)
        run.cancel()
        await run.value
    }
}
