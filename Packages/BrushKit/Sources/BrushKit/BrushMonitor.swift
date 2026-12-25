import Foundation
import Observation

/// Keeps a connection to one handle, and publishes its values and its stored sessions.
@MainActor
@Observable
public final class BrushMonitor {
    public enum Status: Equatable, Sendable {
        case idle, searching, connected, bluetoothOff, notAllowed, unsupported
    }

    /// Where the sessions of a handle go. The closures run on the main actor.
    public struct SessionStore {
        /// The number of the newest session that is already saved for the handle.
        let newestSaved: (HandleReading) -> Int?
        let save: ([StoredSession], HandleReading) -> Void

        public init(newestSaved: @escaping (HandleReading) -> Int?, save: @escaping ([StoredSession], HandleReading) -> Void) {
            self.newestSaved = newestSaved
            self.save = save
        }
    }

    private enum Change { case motor(isRunning: Bool), head, newestSession }

    public private(set) var status = Status.idle
    public private(set) var reading = HandleReading()
    /// The part of the new sessions that is loaded, or nil when no transfer is in progress.
    public private(set) var loadingProgress: Double?

    private static let live: [CharacteristicID] = [
        .handleState, .elapsed, .routineState, .mode, .intensity, .target, .newestSession, .headChip, .battery, .sensorData
    ]
    private static let head: [CharacteristicID] = [.headChip, .headKind, .headRing, .headLimit, .headUse]
    private static let values: [CharacteristicID] = [
        .modelNumber, .serialNumber, .firmware, .battery, .handleState, .routineState, .elapsed, .target, .mode, .routineIDs,
        .intensity, .newestSession
    ] + head

    private let link: BrushLink
    private var connection: Task<Void, Never>?

    public init(link: BrushLink = BrushLink()) { self.link = link }

    /// Connects whenever the handle is awake, until the task is cancelled. A new call ends the one before it.
    public func run(handle identifier: UUID?, sessions store: SessionStore?) async {
        let previous = connection
        let current = Task {
            previous?.cancel()
            await previous?.value
            await stayConnected(to: identifier, store)
        }
        connection = current
        await withTaskCancellationHandler { await current.value } onCancel: { current.cancel() }
    }

    private func stayConnected(to identifier: UUID?, _ store: SessionStore?) async {
        reading = HandleReading()
        defer { status = .idle }
        while !Task.isCancelled {
            do {
                try await link.powerOn()
                status = .searching
                try await link.find(identifier)
                try await link.connect()
                try await follow(store)
            } catch {
                switch error as? BrushError {
                case .bluetoothOff: status = .bluetoothOff
                case .notAllowed: status = .notAllowed
                case .unsupported: status = .unsupported
                default: status = .searching
                }
            }
            link.disconnect()
            reading.endConnection()
            if status == .connected { status = .searching }
            try? await Task.sleep(for: .seconds(1))
        }
    }

    /// Publishes the values of the connected handle until it disconnects.
    private func follow(_ store: SessionStore?) async throws {
        let (changes, continuation) = AsyncStream.makeStream(of: Change.self)
        let listener = link.addListener { [weak self] id, value in
            guard let self else { return }
            let wasBrushing = reading.isBrushing
            let newestSession = reading.newestSession
            reading.apply(value, from: id)
            switch id {
            case .handleState where reading.isBrushing != wasBrushing: continuation.yield(.motor(isRunning: reading.isBrushing))
            case .headChip: continuation.yield(.head)
            // The handle repeats the number during each transfer.
            case .newestSession where reading.newestSession != newestSession: continuation.yield(.newestSession)
            default: break
            }
        }
        let disconnect = link.addDisconnectHandler { continuation.finish() }
        defer {
            link.removeListener(listener)
            link.removeDisconnectHandler(disconnect)
        }
        // The handle ends a connection without a subscription after a few seconds, so subscribe first.
        for id in Self.live where link.has(id) { try await whileConnected { try await link.subscribe(id) } }
        try await refresh(Self.values)
        status = .connected
        if reading.isBrushing {
            try await whileConnected { try await link.setPressureStream(true) }
        } else {
            try await whileConnected { try await load(store) }
        }
        var search: Task<Void, Never>?
        defer { search?.cancel() }
        for await change in changes {
            switch change {
            case let .motor(isRunning):
                search?.cancel()
                try await whileConnected { try await link.setPressureStream(isRunning) }
                if !isRunning {
                    try await refresh(Self.head)
                    search = Task {
                        if await hasNewSession() { continuation.yield(.newestSession) }
                    }
                }
            case .head: try await refresh(Self.head)
            case .newestSession:
                search?.cancel()
                if !reading.isBrushing { try await whileConnected { try await load(store) } }
            }
        }
    }

    /// Waits up to a minute for the session that the handle stores after a brushing. It is not known whether every
    /// handle reports the new number by itself.
    private func hasNewSession() async -> Bool {
        let known = reading.newestSession
        for _ in 0 ..< 12 {
            guard await (try? Task.sleep(for: .seconds(5))) != nil, let value = try? await link.read(.newestSession) else { return false }
            reading.apply(value, from: .newestSession)
            if reading.newestSession != known { return true }
        }
        return false
    }

    private func refresh(_ ids: [CharacteristicID]) async throws {
        for id in ids where link.has(id) {
            try await whileConnected { await reading.apply(try link.read(id), from: id) }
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
    private func load(_ store: SessionStore?) async throws {
        guard let store, link.has(.sessionData), let newest = reading.newestSession else { return }
        let clock = try await link.readClock()
        var oldestWanted = (store.newestSaved(reading) ?? 0) + 1
        // A lower number than the saved one means that the memory of the handle was reset.
        if oldestWanted > newest + 1 { oldestWanted = 1 }
        if oldestWanted <= newest {
            try await link.subscribeToMemory()
            var sessions: [StoredSession] = []
            loadingProgress = 0
            defer { loadingProgress = nil }
            do {
                for number in stride(from: newest, through: oldestWanted, by: -1) {
                    do {
                        // The live view has priority. The session after the brushing starts a new load.
                        guard let session = try await link.session(number, clock: clock, while: { !reading.isBrushing }) else {
                            break
                        }
                        sessions.append(session)
                    } catch BrushError.unreadable { /* The older sessions can still be fine. */ }
                    loadingProgress = Double(newest - number + 1) / Double(newest - oldestWanted + 1)
                }
            } catch {
                // Nothing is saved, so that the next load starts with the same sessions.
                try? await link.endMemoryAccess()
                throw error
            }
            try await link.endMemoryAccess()
            store.save(sessions, reading)
        }
        if abs(clock.offset) > 30, reading.hasStoredAllSessions { try await link.setClock(to: .now) }
    }
}
