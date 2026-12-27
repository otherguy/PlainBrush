@testable import BrushKit
import Foundation

/// An iO handle: it broadcasts what the test sends, but nothing while it is connected.
@MainActor
final class SimulatedOralB: HandleConnection {
    var onEvent: ((ConnectionEvent) -> Void)?
    var onDisconnect: (() -> Void)?
    private(set) var isConnected = false
    let services: [HandleService] = []
    let recordTimeout = Duration.milliseconds(200)

    var values: [CharacteristicID: Data] = [
        .oralBAddress: Data(hex: "0605040302b0"), .oralBBattery: Data(hex: "56631e"), .oralBHead: Data(hex: "005600ef4e00000000"),
        .oralBParts: Data(hex: "1e1e1e1effffffff"), .oralBClock: .littleEndian(800_000_400, bytes: 4), .oralBSession: CapturedOralB.session()
    ]
    var isBluetoothOff = false
    /// The handle accepts the connection and then answers nothing.
    var isSilent = false
    var connectionDelay = Duration.zero
    private(set) var connections = 0
    private(set) var disconnects = 0
    private(set) var writes = 0
    private var onBroadcast: ((Broadcast) -> Void)?

    func send(_ frame: String) {
        if !isConnected { onBroadcast?(Broadcast(oralB: frame)) }
    }

    func powerOn() async throws { if isBluetoothOff { throw BrushError.bluetoothOff } }
    func startListening(to _: UUID, _ onBroadcast: @escaping (Broadcast) -> Void) throws { self.onBroadcast = onBroadcast }
    func stopListening() { onBroadcast = nil }
    func broadcasts(of _: UUID, for _: Duration, endsWithFirst _: Bool) async throws -> [Broadcast] { [] }
    func find(_: UUID?, timeout _: Duration?) async throws {}

    func connect(timeout _: Duration?) async throws {
        connections += 1
        try await Task.sleep(for: connectionDelay)
        isConnected = true
    }

    func disconnect() {
        disconnects += 1
        isConnected = false
    }

    func has(_ id: CharacteristicID) -> Bool { values[id] != nil }
    func subscribe(_: CharacteristicID) async throws {}
    func read(_ id: CharacteristicID) async throws -> Data {
        if isSilent { try await Task.sleep(for: .seconds(60)) }
        try await Task.sleep(for: .milliseconds(1))
        guard isConnected else { throw BrushError.notConnected }
        return values[id] ?? Data()
    }

    func write(_: Data, to _: CharacteristicID) async throws { writes += 1 }
    func addListener(_: @escaping (CharacteristicID, Data) -> Void) -> UUID { UUID() }
    func removeListener(_: UUID) {}
}
