import Foundation

/// An iO tells in its broadcasts what it does. It sends none while something is connected to it, and then no other app can reach it.
/// So the monitor only listens, and connects for a moment when nobody brushes, to read the values that are not in the broadcasts.
/// It writes nothing.
extension BrushMonitor {
    /// What the monitor knows since it heard the handle.
    private struct Contact {
        var broadcast: OralBBroadcast
        var time = ContinuousClock.now
        /// When the handle came to rest. Nil while the user brushes, pauses or uses the menu.
        var restsSince: ContinuousClock.Instant?
        var nextVisit = ContinuousClock.now
        /// True until the first visit after a brushing. The handle can store a session some time after the brushing.
        var expectsSession = true
        var hasFailedVisit = false
        // What an earlier contact knew says nothing about a new session, because the app can miss a brushing.
        var brushing: Brushing?
        /// The last session on the handle at the last visit.
        var lastSession: StoredSession?

        var silence: Duration { time.duration(to: .now) }
        var isAtRest: Bool { [.idle, .charging, .result].contains(broadcast.state) }
    }

    /// The end and the length of the last brushing that the monitor followed.
    private struct Brushing {
        let end: Date
        let seconds: Int
        /// The last session on the handle before the brushing, or nil when no visit has read it.
        let sessionBefore: StoredSession.ID?
    }

    func listen(to identifier: UUID, _ store: Store?) async {
        handle = identifier
        reading = store?.last() ?? HandleReading()
        defer { status = .idle }
        while !Task.isCancelled {
            do {
                try await link.powerOn()
                status = .searching
                try await followBroadcasts(of: identifier, store)
            } catch {
                showStatus(after: error)
            }
            reading.endConnection()
            try? await Task.sleep(for: .seconds(1))
        }
    }

    /// Publishes the values until the task is cancelled or Bluetooth is off.
    private func followBroadcasts(of identifier: UUID, _ store: Store?) async throws {
        var contact: Contact?
        var visit: Task<StoredSession?, any Error>?
        // Broadcasts get lost, also many in a row. In a recording of a real handle, 27 seconds were missing during a brushing.
        let longestSilence = searchInterval * 6
        defer {
            link.stopListening()
            if contact != nil { store?.keep(reading) }
        }
        try link.startListening(to: identifier) { [self] data in
            guard let broadcast = OralBBroadcast(data.manufacturerData) else { return }
            var new = contact.flatMap { $0.silence > longestSilence ? nil : $0 } ?? Contact(broadcast: broadcast)
            new.broadcast = broadcast
            new.time = .now
            new.restsSince = new.isAtRest ? new.restsSince ?? .now : nil
            if broadcast.state == .brushing {
                new.brushing = Brushing(end: .now, seconds: broadcast.elapsed, sessionBefore: new.lastSession?.id)
                new.nextVisit = .now
                new.expectsSession = true
                new.hasFailedVisit = false
                visit?.cancel()
            }
            contact = new
            let model = reading.modelNumber
            change { $0.apply(broadcast) }
            if status != .connected { status = .connected }
            // The model decides the colours to choose from.
            if reading.modelNumber != model { store?.keep(reading) }
        }
        while true {
            try await Task.sleep(for: searchInterval / 10)
            try await link.powerOn()
            guard let current = contact else { continue }
            guard current.silence <= longestSilence else {
                store?.keep(reading)
                contact = nil
                reading.endConnection()
                status = .searching
                continue
            }
            change { $0.advance(to: current.broadcast.elapsed + Int(current.silence / .seconds(1))) }
            guard let rest = current.restsSince, rest + searchInterval / 2 < .now, current.nextVisit < .now else { continue }

            // The first visit after a brushing can still get the session before it.
            let own = current.brushing.flatMap { current.expectsSession && $0.sessionBefore == nil ? nil : $0 }
            let task = Task { try await readValues(of: identifier, after: own, store) }
            visit = task
            let limit = Task {
                try await Task.sleep(for: searchInterval * 3)
                task.cancel()
            }
            // The handle broadcasts again after the disconnection, so that comes after the changes of `contact` below.
            defer {
                limit.cancel()
                link.disconnect()
            }
            let result = await withTaskCancellationHandler { await task.result } onCancel: { task.cancel() }
            visit = nil
            guard case let .success(session) = result else {
                contact?.nextVisit = .now + searchInterval * (current.hasFailedVisit ? 12 : 2)
                contact?.hasFailedVisit = true
                continue
            }
            // The handle can change its last session for a while, so look again until nothing changes.
            let last = current.lastSession
            let isSettled = !current.expectsSession && session?.id == last?.id && session?.duration == last?.duration
            contact?.lastSession = session
            contact?.time = .now
            contact?.nextVisit = .now + searchInterval * (isSettled ? 120 : 12)
            contact?.expectsSession = false
            contact?.hasFailedVisit = false
        }
    }

    /// Connects without a disconnection, and reads the battery, the reminder for the head and the last session.
    private func readValues(of identifier: UUID, after brushing: Brushing?, _ store: Store?) async throws -> StoredSession? {
        try await link.find(identifier, timeout: searchInterval)
        try await link.connect(timeout: nil)
        try await refresh([.oralBAddress, .oralBBattery, .oralBParts, .oralBHead])
        store?.keep(reading)
        // The library recognizes a handle by its address, and then joins its sessions.
        guard reading.serialNumber != nil, link.has(.oralBSession), link.has(.oralBClock) else { return nil }
        let clock = try await ClockReading(oralB: link.read(.oralBClock), at: .now)
        guard var session = try await StoredSession(oralB: link.read(.oralBSession), clock: clock) else { return nil }
        // The clock of a handle that no app has set gives no date, but the monitor knows when a brushing of this length ended.
        if session.startedAt == nil, let brushing, session.id != brushing.sessionBefore, abs(session.duration - brushing.seconds) <= 10 {
            session.setStart(brushing.end - TimeInterval(session.duration))
        }
        try store?.save([session])
        return session
    }
}
