import Foundation

/// The live values of an Oral-B iO, which the handle broadcasts about once a second while it is awake and not connected.
/// `docs/PROTOCOL.md` has the layout and its sources.
struct OralBBroadcast: Equatable {
    enum State: Int {
        case idle = 2, brushing, charging
        case paused = 9
        /// The handle shows how the brushing was.
        case result
    }

    /// Procter & Gamble.
    static let company = 0x00DC
    /// Handles with an older protocol do not say of which series they are, and need a write before they give a session.
    static let oldestProtocol = 8
    /// The company, and the 11 bytes of a handle.
    static let length = 13
    /// The model numbers of the iO handles. Its charger, 0xA2, and older handles belong to the same company.
    private static let models = [0x30 ... 0x3F, 0xA4 ... 0xA7]

    /// The number of the series, for example 9, or nil for one that this version does not know.
    let series: Int?
    /// Nil for the menus, the sleep and the start of the handle.
    let state: State?
    let isPressureTooHigh: Bool
    /// Seconds. An idle handle keeps the time of the last brushing.
    let elapsed: Int
    let modeNumber: Int
    /// Nil while the handle does not count the parts.
    let segmentCount: Int?

    /// Returns nil for data that is not from an iO with a protocol that this version knows. The data starts with the company.
    init?(_ manufacturerData: Data) {
        guard manufacturerData.count >= Self.length, manufacturerData.littleEndian(0 ..< 2) == Self.company else { return nil }
        let bytes = manufacturerData.dropFirst(2).map(Int.init)
        guard bytes[0] >= Self.oldestProtocol, Self.models.contains(where: { $0 ~= bytes[1] }) else { return nil }
        state = State(rawValue: bytes[3])
        isPressureTooHigh = bytes[4] & 0x80 != 0
        elapsed = bytes[5] * 60 + bytes[6]
        modeNumber = bytes[7]
        series = [1: 9, 2: 8, 3: 7, 4: 6, 5: 5, 6: 4, 16: 10][bytes[9]]
        segmentCount = 1 ... 8 ~= bytes[10] ? bytes[10] : nil
    }

    /// The model number for `BrushModel.numbered`. The handle sends none, because each series has several numbers.
    var modelNumber: String { series.map { "iO \($0)" } ?? "iO" }
}

extension ClockReading {
    /// From 1 January 1970, where the time of this device starts, to 1 January 2000, where the clock of an Oral-B starts.
    fileprivate static let oralBStart = 946_684_800

    /// The clock of an Oral-B. A handle that does not send it gives no session a date.
    init(oralB clock: Data, at date: Date) {
        self.init(handle: Self.oralBStart + (clock.number ?? 0), device: date)
    }
}

extension StoredSession {
    /// Reads the last session of an iO. Returns nil when the handle has none, or for a layout that this version does not know.
    init?(oralB record: Data, clock: ClockReading) {
        guard let stamp = record.littleEndian(0 ..< 4), let number = record.littleEndian(4 ..< 6),
              let target = record.littleEndian(6 ..< 8), let duration = record.littleEndian(8 ..< 10),
              let tooHigh = record.littleEndian(10 ..< 12), let mode = record.littleEndian(19 ..< 20),
              let battery = record.littleEndian(20 ..< 21),
              // An empty memory is full of 00, 44 or FF, which give no possible duration.
              1 ... 7200 ~= duration, tooHigh <= duration * 10, battery <= 100 else { return nil }
        // The upper bits are the user in the app of the brand, and the number of parts.
        self.number = number & 0x1FFF
        self.target = target & 0x1FFF
        clockStamp = ClockReading.oralBStart + stamp
        self.duration = duration
        intensity = nil
        modeNumber = mode
        routineID = nil
        pressureSeconds = Double(tooHigh) / 10
        setStart(clock.date(ofStamp: clockStamp))
    }
}
