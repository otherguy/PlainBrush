import Foundation

/// The session memory, the sensor stream and the clock.
public extension BrushLink {
    func subscribeToMemory() async throws {
        for id in [CharacteristicID.selectedSession, .sessionData, .sessionControl] { try await subscribe(id) }
    }

    /// Reads one session with its brush head and pressure. Returns nil when the handle keeps no such session.
    func session(_ number: Int, clock: ClockReading) async throws -> StoredSession? {
        guard let routine = try await record(.routine, of: number), var session = StoredSession(routine: routine) else { return nil }
        session.startedAt = clock.date(ofStamp: session.clockStamp)
        session.head = try await record(.head, of: number).flatMap(StoredSession.HeadUse.init)
        session.pressureSeconds = try await record(.pressure, of: number)?.littleEndian(1 ..< 3).map { Double($0) / 100 }
        return session
    }

    /// Returns nil when the handle keeps no such record. A record that does not match its checksum is read once more.
    private func record(_ type: RecordType, of session: Int) async throws -> Data? {
        for _ in 0 ..< 2 {
            let transfer = try await transfer(type, of: session)
            if transfer.pieces.isEmpty, transfer.status != nil { return nil }
            if transfer.isIntact(session: session) { return transfer.content }
        }
        throw BrushError.timedOut("session \(session)")
    }

    private func transfer(_ type: RecordType, of session: Int) async throws -> RecordTransfer {
        try await write(.littleEndian(session, bytes: 2), to: .selectedSession)
        try await write(Data([UInt8(type.rawValue)]), to: .recordType)
        var transfer = RecordTransfer()
        // The handle answers after the write to the control value. Anything earlier belongs to another transfer.
        let listener = addListener { id, value in
            switch id {
            case .selectedSession: transfer.header = value
            case .sessionData: transfer.pieces.append(value)
            case .sessionControl: transfer.status = value.first.map(Int.init) ?? 0
            default: break
            }
        }
        defer { removeListener(listener) }
        try await write(Data([0]), to: .sessionControl)
        let deadline = ContinuousClock.now + .seconds(8)
        while transfer.status == nil, ContinuousClock.now < deadline, isConnected { try await Task.sleep(for: .milliseconds(20)) }
        onEvent?(.transferred(
            session: session, type: type.rawValue, header: transfer.header, pieces: transfer.pieces, status: transfer.status
        ))
        return transfer
    }

    /// Ends the session transfer. The handle keeps the last record type until it is set back.
    func endMemoryAccess() async throws { try await write(Data([0]), to: .recordType) }

    func readClock() async throws -> ClockReading {
        guard let seconds = try await read(.clock).littleEndian(0 ..< 4) else { throw BrushError.missing(.clock) }
        return ClockReading(handle: seconds, device: .now)
    }

    func setClock(to date: Date) async throws {
        try await write(.littleEndian(Int(date.timeIntervalSince1970), bytes: 4), to: .clock)
    }

    /// The handle sends pressure only while the motor runs and only after this call.
    func setPressureStream(_ isOn: Bool) async throws { try await write(.littleEndian(isOn ? 1 : 0, bytes: 2), to: .sensorMask) }
}
