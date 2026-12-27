import Foundation

public enum HandleState: Int, Codable, Sendable {
    case off = 0, standby, running, charging, shutdown
    case validating = 6
    case background = 7
}

public enum RoutineState: Int, Codable, Sendable {
    case idle = 0, running, paused, complete, endedEarly
}

public enum Intensity: Int, Codable, Sendable {
    case low = 0, medium, high
}

public struct Pressure: Codable, Equatable, Sendable {
    /// The unit is not confirmed.
    public let value: Int
    public let isTooHigh: Bool
}

extension Pressure {
    /// Reads a sensor frame of type 1. Other frame types return nil.
    init?(frame: Data) {
        guard frame.littleEndian(0 ..< 2) == 1, let value = frame.signed16(at: 4), let state = frame.littleEndian(6 ..< 7) else {
            return nil
        }
        self.init(value: value, isTooHigh: state == 2)
    }
}

/// The current values of a handle. Each value stays nil until the handle has sent it.
public struct HandleReading: Codable, Equatable, Sendable {
    public var modelNumber: String?
    public var serialNumber: String?
    public var firmware: String?
    public var battery: Int?
    public var state: HandleState?
    public var routineState: RoutineState?
    public var intensity: Intensity?
    public var elapsed: Int?
    /// The length of the routine in seconds, as the handle gives it.
    public var target: Int?
    public var pressure: Pressure?
    public var newestSession: Int?
    var modeNumber: Int?
    var routineID: Int?
    /// The handle keeps the end of a routine for only 0.03 s, and then it is idle.
    private var lastNonIdleState: RoutineState?
    /// The part of the routine that the handle signals, counted from 0. Not each model sends it.
    private var part: Int?
    private var isLongDeepClean: Bool?
    private var headValues: [CharacteristicID: Data] = [:]

    public init() {}

    public var model: BrushModel? { modelNumber.map(BrushModel.numbered) }
    public var mode: BrushingMode? { model?.mode(number: modeNumber, routineID: routineID) }
    public var isBrushing: Bool { state == .running }

    /// True from the end of a complete routine until the start of the next one. A routine that the user ends early is not complete.
    public var hasCompletedRoutine: Bool { lastNonIdleState == .complete }

    /// The handle stores a session after the routine, about 30 s after an early stop. Until then its clock must not
    /// change, because the start of the session is a value of that clock.
    var hasStoredAllSessions: Bool {
        guard !isBrushing else { return false }
        return switch routineState {
        case .idle, .endedEarly: true
        case .running, .paused, .complete, nil: false
        }
    }

    /// Nil without a chip, and until the handle has sent the use of this chip, which is the last of its values.
    public var head: BrushHead? {
        guard let chip = headValues[.headChip], let use = headValues[.headUse]?.number else { return nil }
        return BrushHead(
            chipID: chip, kind: headValues[.headKind]?.number.flatMap(HeadKind.init), ringID: headValues[.headRing]?.number,
            useSeconds: use, limitSeconds: headLimit ?? BrushHead.usualLimitSeconds
        )
    }

    /// Nil until the handle has sent it. A stored session does not have it.
    var headLimit: Int? { headValues[.headLimit]?.number }

    /// True when the handle finds no chip. A head without a chip looks the same to the handle as no head.
    public var hasNoHead: Bool { headValues[.headChip]?.isAllZero == true }

    /// False when the handle has sent another chip, or that it finds none. It sends the chip of a new head before its use.
    func canHaveHead(withChip chip: Data) -> Bool { headValues[.headChip].map { $0 == chip } ?? true }

    /// The part of the routine that is in progress, counted from 1.
    public var segment: Int? {
        guard let elapsed, let length, length > 0 else { return nil }
        return min(segmentCount, elapsed * segmentCount / length + 1)
    }

    public var segmentCount: Int { model?.segmentCount ?? mode?.segmentCount ?? 6 }

    /// The real length of the routine in seconds. The handle gives 120 for each Deep Clean+, but without an app it goes on for 180.
    public var length: Int? { isLongDeepClean == true ? 180 : target }

    mutating func replaceHead(with other: HandleReading) { headValues = other.headValues }

    /// Takes the head that a session was brushed with. A session does not store the limit of its head.
    mutating func replaceHead(with use: StoredSession.HeadUse) {
        headValues = [
            .headChip: use.chipID, .headRing: .littleEndian(use.ringID, bytes: 2), .headUse: .littleEndian(use.useSeconds, bytes: 2)
        ]
        headValues[.headKind] = use.kind.map { .littleEndian($0.rawValue, bytes: 1) }
    }

    /// Removes the values that are only true during a connection. The next one can be to another handle.
    mutating func endConnection() {
        serialNumber = nil
        newestSession = nil
        state = nil
        routineState = nil
        lastNonIdleState = nil
        elapsed = nil
        part = nil
        isLongDeepClean = nil
        pressure = nil
    }

    mutating func apply(_ data: Data, from id: CharacteristicID) {
        switch id {
        case .modelNumber: modelNumber = data.text
        case .serialNumber: serialNumber = data.text
        case .firmware: firmware = data.text
        case .battery: battery = data.number
        case .handleState:
            state = data.number.flatMap(HandleState.init)
            if !isBrushing { pressure = nil }
        case .routineState:
            routineState = data.number.flatMap(RoutineState.init)
            if routineState != .idle { lastNonIdleState = routineState }
        case .intensity: intensity = data.number.flatMap(Intensity.init)
        case .elapsed:
            elapsed = data.number
            if elapsed == 0 { isLongDeepClean = nil }
        case .part: part = data.number
        case .target: target = data.number
        case .newestSession: newestSession = data.number
        case .mode: modeNumber = data.number
        case .routineIDs: routineID = data.first.map(Int.init)
        case .sensorData: if isBrushing, let value = Pressure(frame: data) { pressure = value }
        case .headChip: if headValues[id] != data { headValues = [id: data] }
        case .headKind, .headRing, .headUse, .headLimit: headValues[id] = data
        default: break
        }
        // The parts show the real length of a Deep Clean+. The handle can send a new part just after its time.
        if mode == .deepCleanPlus, let elapsed, let part, let target, target > 0 {
            if part < (elapsed - 1) * segmentCount / target {
                isLongDeepClean = true
            } else if part > (elapsed + 1) * segmentCount / 180 {
                isLongDeepClean = false
            }
        }
    }
}
