import Foundation

public enum HandleState: Int, Sendable {
    case off = 0, standby, running, charging, shutdown
    case validating = 6
    case background = 7
}

public enum RoutineState: Int, Sendable {
    case idle = 0, running, paused, complete, endedEarly
}

public enum Intensity: Int, Codable, Sendable {
    case low = 0, medium, high
}

public struct Pressure: Equatable, Sendable {
    /// The highest value seen without the "too high" state was 263, the lowest with it 300. The unit is not confirmed.
    public static let limit = 300

    public let value: Int
    public let isTooHigh: Bool

    public init(value: Int, isTooHigh: Bool) {
        self.value = value
        self.isTooHigh = isTooHigh
    }

    /// Reads a sensor frame of type 1. Other frame types return nil.
    init?(frame: Data) {
        guard frame.littleEndian(0 ..< 2) == 1, let value = frame.signed16(at: 4), let state = frame.littleEndian(6 ..< 7) else {
            return nil
        }
        self.init(value: value, isTooHigh: state == 2)
    }
}

/// The current values of a handle. Each value stays nil until the handle has sent it.
public struct HandleReading: Equatable, Sendable {
    public var modelNumber: String?
    public var serialNumber: String?
    public var firmware: String?
    public var battery: Int?
    public var state: HandleState?
    public var routineState: RoutineState?
    public var intensity: Intensity?
    public var elapsed: Int?
    public var target: Int?
    public var pressure: Pressure?
    public var newestSession: Int?
    var modeNumber: Int?
    var routineID: Int?
    private var headValues: [CharacteristicID: Data] = [:]

    public init() {}

    public var model: BrushModel? { modelNumber.map(BrushModel.numbered) }
    public var mode: BrushingMode? { model?.mode(number: modeNumber, routineID: routineID) }
    public var isBrushing: Bool { state == .running }

    public var head: BrushHead? {
        guard let chip = headValues[.headChip] else { return nil }
        func number(_ id: CharacteristicID) -> Int { headValues[id]?.number ?? 0 }
        return BrushHead(
            chipID: chip, kind: number(.headKind), ringID: number(.headRing),
            useSeconds: number(.headUse), limitSeconds: number(.headLimit)
        )
    }

    /// The part of the routine that is in progress, counted from 1.
    public var segment: Int? {
        guard let elapsed, let target, target > 0 else { return nil }
        return min(segmentCount, elapsed * segmentCount / target + 1)
    }

    public var segmentCount: Int { mode?.segmentCount ?? 6 }

    public mutating func apply(_ data: Data, from id: CharacteristicID) {
        switch id {
        case .modelNumber: modelNumber = data.text
        case .serialNumber: serialNumber = data.text
        case .firmware: firmware = data.text
        case .battery: battery = data.number
        case .handleState:
            state = data.number.flatMap(HandleState.init)
            if !isBrushing { pressure = nil }
        case .routineState: routineState = data.number.flatMap(RoutineState.init)
        case .intensity: intensity = data.number.flatMap(Intensity.init)
        case .elapsed: elapsed = data.number
        case .target: target = data.number
        case .newestSession: newestSession = data.number
        case .mode: modeNumber = data.number
        case .routineIDs: routineID = data.first.map(Int.init)
        case .sensorData: if isBrushing, let value = Pressure(frame: data) { pressure = value }
        case .headChip, .headKind, .headRing, .headUse, .headLimit: headValues[id] = data
        default: break
        }
    }
}
