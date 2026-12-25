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

/// One connection to a handle, with async reads, writes and subscriptions. `BrushLink` is the one over Bluetooth.
@MainActor
public protocol HandleConnection: AnyObject {
    /// Called for everything that happens on the connection.
    var onEvent: ((ConnectionEvent) -> Void)? { get set }
    /// Called when a connection ends, also when Bluetooth is switched off.
    var onDisconnect: (() -> Void)? { get set }
    var isConnected: Bool { get }
    /// How long the handle gets to send a record from its memory.
    var recordTimeout: Duration { get }

    func powerOn() async throws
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
