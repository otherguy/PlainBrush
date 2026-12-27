/// A characteristic of the brush, named by the last four digits of its UUID.
/// Identifiers outside the Philips and Bluetooth SIG ranges are the whole UUID, because other brands use UUIDs that differ
/// only at the end.
public struct CharacteristicID: RawRepresentable, Codable, Hashable, Sendable, ExpressibleByStringLiteral, CustomStringConvertible {
    static let philipsBase = "477EA600-A260-11E4-AE37-0002A5D5"

    public let rawValue: String

    public init(rawValue: String) { self.rawValue = rawValue }
    public init(stringLiteral value: String) { rawValue = value }

    public var description: String { rawValue }

    public static let battery: Self = "2A19"
    public static let modelNumber: Self = "2A24"
    public static let serialNumber: Self = "2A25"
    public static let firmware: Self = "2A26"
    public static let handleState: Self = "4010"
    public static let routineIDs: Self = "4022"
    public static let clock: Self = "4050"
    public static let mode: Self = "4080"
    public static let routineState: Self = "4082"
    public static let elapsed: Self = "4090"
    public static let target: Self = "4091"
    public static let part: Self = "40A0"
    public static let intensity: Self = "40B0"
    public static let newestSession: Self = "40D0"
    public static let sessionCount: Self = "40D2"
    public static let recordType: Self = "40D5"
    public static let selectedSession: Self = "40E0"
    public static let sessionData: Self = "4100"
    public static let sessionControl: Self = "4110"
    public static let sensorMask: Self = "4120"
    public static let sensorData: Self = "4130"
    public static let headKind: Self = "4220"
    public static let headChip: Self = "4230"
    public static let headLimit: Self = "4280"
    public static let headUse: Self = "4290"
    public static let headRing: Self = "42C0"

    /// The Bluetooth address, which stays the same for a handle.
    static let oralBAddress = oralB("FF01")
    static let oralBBattery = oralB("FF05")
    static let oralBClock = oralB("FF22")
    /// The seconds of each part of a brushing.
    static let oralBParts = oralB("FF26")
    static let oralBSession = oralB("FF29")
    /// The reminder to replace the brush head.
    static let oralBHead = oralB("FF2D")

    static func oralB(_ digits: String) -> Self { Self(rawValue: "A0F0\(digits)-5047-4D53-8208-4F72616C2D42") }

    /// The only values that BrushKit changes: session transfer, sensor stream and clock.
    /// `4010` and `4082` could start the motor, and the meaning of `4420` is not known for every model. BrushKit writes nothing
    /// to an Oral-B, because one of its values also resets the handle.
    static let writable: Set<Self> = [.recordType, .selectedSession, .sessionControl, .sensorMask, .clock]
}
