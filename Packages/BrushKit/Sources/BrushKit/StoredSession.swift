import Foundation

/// CRC-16 with polynomial 0x1021 and start value 0xFFFF.
func checksum(_ data: Data) -> Int {
    data.reduce(0xFFFF) { crc, byte in
        (0 ..< 8).reduce(crc ^ Int(byte) << 8) { value, _ in (value << 1 ^ (value & 0x8000 != 0 ? 0x1021 : 0)) & 0xFFFF }
    }
}

enum RecordType: Int {
    case routine = 0
    case head = 4
    case pressure = 5
}

/// One answer of the session memory: a header on `40E0`, then the data on `4100` in one or more pieces.
struct RecordTransfer {
    var header = Data()
    var pieces: [Data] = []
    var status: Int?

    /// The data without the leading byte that numbers each piece.
    var content: Data { pieces.reduce(Data()) { $0 + $1.dropFirst() } }

    /// Compares the data with the session, length and checksum in the header.
    func isIntact(session: Int) -> Bool {
        header.littleEndian(0 ..< 2) == session && header.littleEndian(2 ..< 4) == content.count
            && header.littleEndian(6 ..< 8) == checksum(content)
    }

    /// Returns nil when the handle keeps no such record.
    func record(ofSession session: Int) throws -> Data? {
        if isIntact(session: session) { return content }
        guard let status else { throw BrushError.timedOut("session \(session)") }
        if status == 1, pieces.isEmpty { return nil }
        throw BrushError.unreadable(session: session)
    }
}

/// A brushing session from the memory of the handle.
public struct StoredSession: Codable, Equatable, Sendable {
    public struct HeadUse: Codable, Equatable, Sendable {
        public let chipID: Data
        public let kind: HeadKind?
        public let ringID: Int
        public let useSeconds: Int
    }

    public let number: Int
    /// The start on the clock of the handle, which can count from any point in time.
    public let clockStamp: Int
    public let duration: Int
    public let target: Int
    public let intensity: Intensity?
    let modeNumber: Int
    let routineID: Int?
    /// Nil when the handle read no chip, for example because the head was already removed.
    public internal(set) var head: HeadUse?
    /// Seconds with too much pressure.
    public internal(set) var pressureSeconds: Double?
    public var hadTooMuchPressure: Bool { (pressureSeconds ?? 0) > 0 }
    /// Nil when the session is from an earlier run of the clock of the handle that was not set.
    public internal(set) var startedAt: Date?
    public var endedAt: Date? { startedAt.map { $0 + TimeInterval(duration) } }
    /// The seconds from UTC to the time on the clock where the app loaded the session.
    var utcOffset: Int?

    /// The start, moved so that it has the time of day of the place where the app loaded the session. A brushing at 7:00 stays
    /// a brushing at 7:00 after a trip to another time zone.
    public func localStart(calendar: Calendar = .current) -> Date? {
        guard let startedAt, let utcOffset else { return startedAt }
        // The clocks of the other time zone can change between the start and the same time of day there, so the second look
        // at its offset is the right one.
        let clock = startedAt + TimeInterval(utcOffset)
        let near = clock - TimeInterval(calendar.timeZone.secondsFromGMT(for: startedAt))
        return clock - TimeInterval(calendar.timeZone.secondsFromGMT(for: near))
    }

    /// A session that no handle stored.
    init(number: Int, startedAt: Date, duration: Int, modeNumber: Int = 0, pressureSeconds: Double, head: HeadUse) {
        self.number = number
        self.startedAt = startedAt
        self.duration = duration
        self.modeNumber = modeNumber
        self.pressureSeconds = pressureSeconds
        self.head = head
        clockStamp = Int(startedAt.timeIntervalSince1970)
        target = 120
        intensity = .high
        routineID = nil
    }

    /// Reads a record of type 0. Returns nil for a layout that this version does not know.
    init?(routine record: Data) {
        guard let stamp = record.littleEndian(0 ..< 4), let number = record.littleEndian(4 ..< 6),
              let duration = record.littleEndian(6 ..< 8), let target = record.littleEndian(8 ..< 10),
              let mode = record.littleEndian(10 ..< 11), let intensity = record.littleEndian(11 ..< 12),
              target > 0 else { return nil }
        self.number = number
        clockStamp = stamp
        self.duration = duration
        self.target = target
        self.intensity = Intensity(rawValue: intensity)
        modeNumber = mode
        routineID = record.littleEndian(12 ..< 13)
    }

    public func mode(on model: BrushModel) -> BrushingMode? { model.mode(number: modeNumber, routineID: routineID) }

    mutating func setStart(_ date: Date?) {
        startedAt = date
        utcOffset = date.map(TimeZone.current.secondsFromGMT)
    }
}

extension StoredSession: Identifiable {
    /// Unique for a handle. After a reset of its memory, the handle uses the numbers again.
    public var id: String { "\(number)/\(clockStamp)" }
}

extension StoredSession.HeadUse {
    /// Reads a record of type 4.
    init?(record: Data) {
        guard let kind = record.littleEndian(0 ..< 1), let use = record.littleEndian(8 ..< 10),
              let ring = record.littleEndian(10 ..< 12) else { return nil }
        let chip = Data(record.dropFirst().prefix(7))
        guard !chip.isAllZero else { return nil }
        self.init(chipID: chip, kind: HeadKind(rawValue: kind), ringID: ring, useSeconds: use)
    }
}

public extension [StoredSession] {
    /// Gives the sessions of one load, the newest first, their dates. The clock of a handle can start again from 0. So a
    /// session that ends after the start of the next one, or after now, is from an earlier run of the clock, as are all sessions
    /// before it. A run that shows no such overlap is not found.
    mutating func setDates(with clock: ClockReading) {
        // The start, the length and the clock are rounded, so a session can seem to end a moment after now.
        let tolerance = 5
        var latestEnd = clock.handle
        var isCurrentRun = true
        for index in indices {
            let stamp = self[index].clockStamp
            isCurrentRun = isCurrentRun && stamp + self[index].duration <= latestEnd + tolerance
            latestEnd = stamp
            self[index].setStart(isCurrentRun ? clock.date(ofStamp: stamp) : clock.date(ofEarlierStamp: stamp))
        }
    }
}

/// The clock of the handle compared with the clock of this device, read at the same moment.
public struct ClockReading: Equatable, Sendable {
    /// Sonicare handles with Bluetooth did not exist before this date (1 January 2015).
    static let earliestSession = Date(timeIntervalSince1970: 1_420_070_400)

    public let handle: Int
    public let device: Date

    /// Seconds that the handle is behind this device.
    public var offset: TimeInterval { device.timeIntervalSince1970 - TimeInterval(handle) }

    /// Returns nil when the stamp cannot come from the current run of the clock, because the clock was changed since.
    public func date(ofStamp stamp: Int) -> Date? {
        guard stamp <= handle else { return nil }
        let date = Date(timeIntervalSince1970: TimeInterval(stamp) + offset)
        return date >= Self.earliestSession ? date : nil
    }

    /// Returns nil when the clock was not set in that earlier run, because only a clock that was set counts Unix time.
    func date(ofEarlierStamp stamp: Int) -> Date? {
        let date = Date(timeIntervalSince1970: TimeInterval(stamp))
        return date >= Self.earliestSession && date <= device ? date : nil
    }
}
