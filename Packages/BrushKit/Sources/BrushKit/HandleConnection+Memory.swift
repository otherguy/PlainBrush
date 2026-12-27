import Foundation

/// The session memory, the sensor stream and the clock.
public extension HandleConnection {
    func subscribeToMemory() async throws {
        for id in [CharacteristicID.selectedSession, .sessionData, .sessionControl] { try await subscribe(id) }
    }

    /// Reads one session with its brush head and pressure. Returns nil when the handle keeps no such session.
    /// Throws `interrupted` as soon as `isWanted` returns false.
    func session(_ number: Int, clock: ClockReading, while isWanted: () -> Bool = { true }) async throws -> StoredSession? {
        guard let routine = try await record(.routine, of: number, while: isWanted) else { return nil }
        guard var session = StoredSession(routine: routine) else { throw BrushError.unreadable(session: number) }
        session.startedAt = clock.date(ofStamp: session.clockStamp)
        session.utcOffset = session.startedAt.map(TimeZone.current.secondsFromGMT)
        session.head = try await detail(.head, of: number, while: isWanted).flatMap(StoredSession.HeadUse.init)
        session.pressureSeconds = try await detail(.pressure, of: number, while: isWanted)?.littleEndian(1 ..< 3)
            .map { Double($0) / 100 }
        return session
    }

    /// A session is worth keeping without its brush head or its pressure.
    private func detail(_ type: RecordType, of session: Int, while isWanted: () -> Bool) async throws -> Data? {
        do {
            return try await record(type, of: session, while: isWanted)
        } catch BrushError.unreadable, BrushError.timedOut {
            return nil
        }
    }

    /// Returns nil when the handle keeps no such record. A record that does not match its checksum is read once more.
    private func record(_ type: RecordType, of session: Int, while isWanted: () -> Bool) async throws -> Data? {
        do {
            return try await transfer(type, of: session, while: isWanted).record(ofSession: session)
        } catch BrushError.unreadable {
            return try await transfer(type, of: session, while: isWanted).record(ofSession: session)
        }
    }

    private func transfer(_ type: RecordType, of session: Int, while isWanted: () -> Bool) async throws -> RecordTransfer {
        guard isWanted() else { throw BrushError.interrupted }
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
        let deadline = ContinuousClock.now + recordTimeout
        while transfer.status == nil, ContinuousClock.now < deadline, isConnected {
            guard isWanted() else { throw BrushError.interrupted }
            try await Task.sleep(for: .milliseconds(20))
        }
        guard isConnected else { throw BrushError.disconnected }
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

    /// The handle sends pressure only while the motor runs and only after this call. Some models have no pressure sensor.
    func setPressureStream(_ isOn: Bool) async throws {
        guard has(.sensorMask) else { return }
        try await write(.littleEndian(isOn ? 1 : 0, bytes: 2), to: .sensorMask)
    }
}
