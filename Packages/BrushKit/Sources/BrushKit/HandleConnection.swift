import Foundation

public enum ConnectionEvent {
    case found(name: String, signal: Int, manufacturerData: Data)
    case connected(name: String)
    case disconnected((any Error)?)
    case read(CharacteristicID, Data)
    case notified(CharacteristicID, Data)
    case wrote(CharacteristicID, Data)
    case transferred(session: Int, type: Int, header: Data, pieces: [Data], status: Int?)
}

/// What a device sends to everyone while it is not connected.
public struct Broadcast: Sendable {
    public var name: String?
    public var services: [CharacteristicID] = []
    /// Starts with the two bytes of the company.
    public var manufacturerData = Data()
    public var serviceData: [CharacteristicID: Data] = [:]
    public var time = ContinuousClock.now

    /// True for an Oral-B that `BrushMonitor` can follow.
    public var isFromKnownOralB: Bool { OralBBroadcast(manufacturerData) != nil }
}

public struct HandleService: Sendable {
    public let id: CharacteristicID
    public let characteristics: [HandleCharacteristic]
}

public struct HandleCharacteristic: Sendable {
    public enum Property: String, CaseIterable, Sendable {
        case read, write, notify, indicate
        case quickWrite = "write without response"
    }

    public let id: CharacteristicID
    public let properties: Set<Property>
}

/// One connection to a handle, with async reads, writes and subscriptions. `BrushLink` is the one over Bluetooth.
@MainActor
public protocol HandleConnection: AnyObject {
    /// Called for everything that happens on the connection.
    var onEvent: ((ConnectionEvent) -> Void)? { get set }
    /// Called when a connection ends, also when Bluetooth is switched off.
    var onDisconnect: (() -> Void)? { get set }
    var isConnected: Bool { get }
    /// The services with their characteristics, in the order that the handle lists them.
    var services: [HandleService] { get }
    /// How long the handle gets to send a record from its memory.
    var recordTimeout: Duration { get }

    func powerOn() async throws
    /// Collects the broadcasts of a handle, with repetitions. The result is empty when the handle sleeps or is connected.
    /// With `endsWithFirst`, it returns a moment after the first broadcast.
    func broadcasts(of identifier: UUID, for duration: Duration, endsWithFirst: Bool) async throws -> [Broadcast]
    /// Calls the closure for each broadcast of a handle, with repetitions, until `stopListening`.
    func startListening(to identifier: UUID, _ onBroadcast: @escaping (Broadcast) -> Void) throws
    func stopListening()
    func find(_ identifier: UUID?, timeout: Duration?) async throws
    func connect(timeout: Duration?) async throws
    func disconnect()

    func has(_ id: CharacteristicID) -> Bool
    func subscribe(_ id: CharacteristicID) async throws
    @discardableResult func read(_ id: CharacteristicID) async throws -> Data
    /// Refuses each characteristic that is not in `CharacteristicID.writable`.
    func write(_ value: Data, to id: CharacteristicID) async throws

    /// Calls the closure for each value that the handle sends by itself, until `removeListener`.
    func addListener(_ listener: @escaping (CharacteristicID, Data) -> Void) -> UUID
    func removeListener(_ token: UUID)
}
