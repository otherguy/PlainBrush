import Foundation
import Observation

/// Keeps a connection to one handle, and publishes its values and its stored sessions. It follows an Oral-B by its broadcasts.
@MainActor
@Observable
public final class BrushMonitor {
    public enum Status: Equatable, Sendable {
        case idle, searching, connected, bluetoothOff, notAllowed, unsupported
    }

    /// Where the values and the sessions of a handle go. The closures run on the main actor.
    public struct Store {
        /// Gets the serial number of the handle, and returns the number of the newest session in its last save. After a
        /// reset of its memory, the handle starts again at 1, so this is not always the highest number. A reset stays
        /// unnoticed when the handle has stored as many sessions again before the next load.
        let newestSaved: (String) throws -> Int?
        /// Gets the new sessions of each load that reached its end, the newest first, or none. It must throw when the sessions are not safe, because the clock
        /// that gives them their dates changes after it.
        let save: ([StoredSession]) throws -> Void
        /// Gets the values at the start and at the end of each connection.
        let keep: (HandleReading) -> Void
        /// The values that `keep` got last. The broadcasts of an Oral-B have only a part of its values.
        let last: () -> HandleReading?

        public init(
            newestSaved: @escaping (String) throws -> Int?, save: @escaping ([StoredSession]) throws -> Void,
            keep: @escaping (HandleReading) -> Void, last: @escaping () -> HandleReading? = { nil }
        ) {
            self.newestSaved = newestSaved
            self.save = save
            self.keep = keep
            self.last = last
        }
    }

    private enum Change { case motor(isRunning: Bool), newestSession }

    public internal(set) var status = Status.idle
    /// The handle that `status` and `reading` belong to, or nil for any handle.
    public internal(set) var handle: UUID?
    public internal(set) var reading = HandleReading()
    /// The part of the new sessions that is loaded, or nil when no transfer is in progress.
    public private(set) var loadingProgress: Double?

    private static let live: [CharacteristicID] = [
        .handleState, .elapsed, .part, .routineState, .mode, .intensity, .target, .newestSession, .headChip, .battery, .sensorData
    ]
    private static let head: [CharacteristicID] = [.headChip, .headKind, .headRing, .headLimit, .headUse]
    private static let values: [CharacteristicID] = [
        .modelNumber, .serialNumber, .firmware, .battery, .handleState, .routineState, .elapsed, .target, .mode, .routineIDs,
        .part, .intensity, .newestSession
    ] + head

    let link: any HandleConnection
    private var connection: Task<Void, Never>?

    /// The time between two looks for a session or a brush head that the handle does not report. The times for an Oral-B are
    /// multiples of it.
    let searchInterval: Duration

    public init(link: any HandleConnection, searchInterval: Duration = .seconds(5)) {
        self.link = link
        self.searchInterval = searchInterval
    }

    /// Connects whenever the handle is awake, until the task is cancelled. A new call ends the one before it.
    public func run(handle identifier: UUID?, of brand: HandleBrand = .sonicare, store: Store?) async {
        let previous = connection
        let current = Task {
            previous?.cancel()
            await previous?.value
            if brand == .oralB, let identifier { await listen(to: identifier, store) } else { await stayConnected(to: identifier, store) }
        }
        connection = current
        await withTaskCancellationHandler { await current.value } onCancel: { current.cancel() }
    }

    private func stayConnected(to identifier: UUID?, _ store: Store?) async {
        handle = identifier
        reading = HandleReading()
        defer { status = .idle }
        while !Task.isCancelled {
            do {
                try await link.powerOn()
                status = .searching
                try await link.find(identifier, timeout: nil)
                try await link.connect(timeout: nil)
                try await follow(store)
            } catch {
                showStatus(after: error)
            }
            link.disconnect()
            // Without an identifier, the next connection can be to another handle, which does not replace each value.
            if identifier == nil { reading = HandleReading() } else { reading.endConnection() }
            if status == .connected { status = .searching }
            try? await Task.sleep(for: .seconds(1))
        }
    }

    func showStatus(after error: any Error) {
        status = switch error as? BrushError {
        case .bluetoothOff: .bluetoothOff
        case .notAllowed: .notAllowed
        case .unsupported: .unsupported
        default: .searching
        }
    }

    /// Publishes the values of the connected handle until it disconnects.
    private func follow(_ store: Store?) async throws {
        let (changes, continuation) = AsyncStream.makeStream(of: Change.self)
        // The user can change the head and the mode during a load, so these reads do not wait for its end.
        let (outdated, outdatedValues) = AsyncStream.makeStream(of: [CharacteristicID].self)
        let refresher = Task { for await ids in outdated { try? await refresh(ids) } }
        defer { refresher.cancel() }
        let listener = link.addListener { [self] id, value in
            let wasBrushing = reading.isBrushing
            let newestSession = reading.newestSession
            apply(value, from: id)
            switch id {
            case .handleState where reading.isBrushing != wasBrushing: continuation.yield(.motor(isRunning: reading.isBrushing))
            case .headChip: outdatedValues.yield(Self.head)
            // Some models name the mode only here.
            case .mode: outdatedValues.yield([.routineIDs])
            // The handle repeats the number during each transfer.
            case .newestSession where reading.newestSession != newestSession: continuation.yield(.newestSession)
            default: break
            }
        }
        link.onDisconnect = { continuation.finish() }
        defer {
            link.removeListener(listener)
            link.onDisconnect = nil
        }
        // The handle ends a connection without a subscription after a few seconds, so subscribe first.
        for id in Self.live where link.has(id) { try await whileConnected { try await link.subscribe(id) } }
        try await refresh(Self.values)
        status = .connected
        store?.keep(reading)
        defer { store?.keep(reading) }
        // philips_sonicare_ble says that a handle does not report each head, for example one that was attached while it
        // slept. The user cannot change the head of a running handle.
        let headCheck = Task {
            while await (try? Task.sleep(for: searchInterval)) != nil {
                if !reading.isBrushing { try? await refresh(Self.head) }
            }
        }
        defer { headCheck.cancel() }
        var search: Task<Void, Never>?
        defer { search?.cancel() }
        func loadAndSearch() async throws {
            try await whileConnected { try await load(store) }
            search = Task {
                await waitForNewSession()
                if !Task.isCancelled { continuation.yield(.newestSession) }
            }
        }
        if reading.isBrushing {
            try await whileConnected { try await link.setPressureStream(true) }
        } else {
            try await loadAndSearch()
        }
        for await change in changes {
            switch change {
            case let .motor(isRunning):
                search?.cancel()
                try await whileConnected { try await link.setPressureStream(isRunning) }
                if !isRunning {
                    try await refresh(Self.head)
                    try await loadAndSearch()
                }
            case .newestSession:
                search?.cancel()
                if !reading.isBrushing { try await whileConnected { try await load(store) } }
            }
        }
    }

    /// Waits up to a minute for a session that the handle stores after a pause. It is not known whether every handle
    /// reports the new number by itself.
    private func waitForNewSession() async {
        let known = reading.newestSession
        for _ in 0 ..< 12 where !Task.isCancelled && reading.newestSession == known {
            try? await Task.sleep(for: searchInterval)
            try? await refresh([.newestSession])
        }
    }

    private func apply(_ value: Data, from id: CharacteristicID) { change { $0.apply(value, from: id) } }

    /// Publishes only a changed value, because the page draws itself again after each one.
    func change(_ change: (inout HandleReading) -> Void) {
        var new = reading
        change(&new)
        if new != reading { reading = new }
    }

    func refresh(_ ids: [CharacteristicID]) async throws {
        for id in ids where link.has(id) {
            try await whileConnected { await apply(try link.read(id), from: id) }
        }
    }

    /// A model can refuse a single value or transfer. Only a lost connection or a cancelled task ends the work.
    private func whileConnected(_ work: () async throws -> Void) async throws {
        do {
            try await work()
        } catch {
            if !link.isConnected || Task.isCancelled { throw error }
        }
    }

    /// Saves the sessions that are new on the handle, then sets its clock. The clock comes last because the date of a
    /// session follows from the clock that the handle had when it stored the session.
    private func load(_ store: Store?) async throws {
        guard let store, link.has(.sessionData), link.has(.recordType), !reading.isBrushing else { return }
        // The number of the newest session and the count belong to the selected record type (philips_sonicare_ble). A
        // connection that was lost during a load leaves another type selected.
        try await link.endMemoryAccess()
        try await apply(link.read(.newestSession), from: .newestSession)
        guard let serialNumber = reading.serialNumber, let newest = reading.newestSession else { return }
        let hadStoredAllSessions = reading.hasStoredAllSessions
        let clock = try await link.readClock()
        var newestSaved = try store.newestSaved(serialNumber) ?? 0
        // A lower number than the saved one means that the memory of the handle was reset.
        if newestSaved > newest { newestSaved = 0 }
        let sessions = newestSaved < newest ? try await sessions(from: newest, downTo: newestSaved, clock: clock) : []
        try store.save(sessions)
        // Without its date now, the newest session needs this clock at the next load.
        guard newestSaved == newest || sessions.first?.number == newest else { return }
        guard abs(clock.offset) > 30, hadStoredAllSessions else { return }
        // The handle reports an idle routine shortly before it lists the session, so look again after a while. A brushing
        // that starts ends the wait, because its pressure stream starts only after this load.
        let end = ContinuousClock.now + searchInterval
        while ContinuousClock.now < end, link.isConnected, !reading.isBrushing, reading.newestSession == newest {
            try await Task.sleep(for: .milliseconds(50))
        }
        try await apply(link.read(.newestSession), from: .newestSession)
        guard reading.newestSession == newest else { return try await load(store) }
        if reading.hasStoredAllSessions { try await link.setClock(to: .now) }
    }

    /// Reads the sessions after the saved one, the newest first. After an error nothing is saved, so that the next
    /// load starts with the same sessions.
    private func sessions(from newest: Int, downTo newestSaved: Int, clock: ClockReading) async throws -> [StoredSession] {
        try await link.subscribeToMemory()
        loadingProgress = 0
        defer { loadingProgress = nil }
        defer { try? await link.endMemoryAccess() }
        // A full memory drops its oldest sessions, so there can be fewer sessions than numbers.
        let numbers = newest - newestSaved
        let kept = await (try? link.read(.sessionCount))?.number ?? 0
        let total = kept > 0 ? min(kept, numbers) : numbers
        var sessions: [StoredSession] = []
        var emptyNumbers = 0
        for number in stride(from: newest, to: newestSaved, by: -1) {
            do {
                // The live view has priority. The session after the brushing starts a new load.
                guard let session = try await link.session(number, while: { !reading.isBrushing }) else {
                    // A handle can skip a number. Ten in a row are sessions that a full memory dropped.
                    emptyNumbers += 1
                    if emptyNumbers == 10 { break }
                    continue
                }
                emptyNumbers = 0
                sessions.append(session)
            } catch BrushError.unreadable { /* The older sessions can still be fine. */ }
            loadingProgress = min(Double(newest - number + 1) / Double(total), 1)
        }
        sessions.setDates(with: clock)
        return sessions
    }
}
