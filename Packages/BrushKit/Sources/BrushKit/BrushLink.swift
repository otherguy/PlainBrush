import CoreBluetooth
import Foundation

public enum BrushError: Error, Equatable {
    case bluetoothOff
    case notAllowed
    case unsupported
    case notConnected
    case missing(CharacteristicID)
    case notWritable(CharacteristicID)
    case timedOut(String)
    /// The handle sent a record that is damaged or has a layout that this version does not know.
    case unreadable(session: Int)
    case interrupted
    case busy(String)
    case disconnected
}

/// One Bluetooth connection to a handle, with async reads, writes and subscriptions.
@MainActor
public final class BrushLink: NSObject {
    public enum Event {
        case found(name: String, signal: Int, manufacturerData: Data)
        case connected(name: String)
        case disconnected((any Error)?)
        case read(CharacteristicID, Data)
        case notified(CharacteristicID, Data)
        case wrote(CharacteristicID, Data)
        case transferred(session: Int, type: Int, header: Data, pieces: [Data], status: Int?)
    }

    /// The service that a handle advertises while it is awake.
    public static let advertisedService = CBUUID(string: CharacteristicID.philipsBase + "0001")

    /// Called for everything that happens on the link.
    public var onEvent: ((Event) -> Void)?

    private var central: CBCentralManager?
    private var peripheral: CBPeripheral?
    private var characteristics: [CharacteristicID: CBCharacteristic] = [:]
    private var waiting: [String: CheckedContinuation<Data, any Error>] = [:]
    private var listeners: [UUID: (CharacteristicID, Data) -> Void] = [:]
    private var disconnectHandlers: [UUID: () -> Void] = [:]

    override public init() { super.init() }

    public var isConnected: Bool { peripheral?.state == .connected }

    /// The services with their characteristics, in the order that the handle lists them.
    public var services: [CBService] { peripheral?.services ?? [] }

    // MARK: Connection

    public func powerOn() async throws {
        if central?.state == .poweredOn { return }
        try await perform("power", timeout: nil) {
            if let central {
                centralManagerDidUpdateState(central)
            } else {
                central = CBCentralManager(delegate: self, queue: .main, options: [CBCentralManagerOptionShowPowerAlertKey: false])
            }
        }
    }

    /// Selects the handle with this identifier, or the first handle that advertises.
    /// Waits until a handle is awake. A known handle is selected at once, and `connect` then waits for it.
    public func find(_ identifier: UUID?, timeout: Duration? = nil) async throws {
        guard let central else { throw BrushError.notConnected }
        if let identifier, let known = central.retrievePeripherals(withIdentifiers: [identifier]).first {
            peripheral = known
            return
        }
        if let linked = central.retrieveConnectedPeripherals(withServices: [Self.advertisedService]).first {
            peripheral = linked
            return
        }
        peripheral = nil
        defer { central.stopScan() }
        try await perform("find", timeout: timeout) { central.scanForPeripherals(withServices: [Self.advertisedService]) }
    }

    /// Connects and lists all characteristics. Without a timeout it waits until the handle wakes up.
    public func connect(timeout: Duration? = nil) async throws {
        guard let central, let peripheral else { throw BrushError.notConnected }
        peripheral.delegate = self
        characteristics = [:]
        try await perform("connect", timeout: timeout) { central.connect(peripheral) }
        onEvent?(.connected(name: peripheral.name ?? ""))
        try await perform("services", timeout: .seconds(20)) { peripheral.discoverServices(nil) }
        for service in services {
            try await perform("characteristics \(service.uuid)", timeout: .seconds(20)) {
                peripheral.discoverCharacteristics(nil, for: service)
            }
            for item in service.characteristics ?? [] { characteristics[CharacteristicID(item.uuid)] = item }
        }
    }

    public func disconnect() {
        guard let peripheral else { return }
        central?.cancelPeripheralConnection(peripheral)
    }

    // MARK: Values

    public func has(_ id: CharacteristicID) -> Bool { characteristics[id] != nil }

    public func subscribe(_ id: CharacteristicID) async throws {
        let item = try characteristic(id)
        try await perform("subscribe \(id)", timeout: .seconds(15)) { peripheral?.setNotifyValue(true, for: item) }
    }

    @discardableResult
    public func read(_ id: CharacteristicID) async throws -> Data {
        let item = try characteristic(id)
        return try await perform("read \(id)", timeout: .seconds(15)) { peripheral?.readValue(for: item) }
    }

    public func write(_ value: Data, to id: CharacteristicID) async throws {
        guard CharacteristicID.writable.contains(id) else { throw BrushError.notWritable(id) }
        let item = try characteristic(id)
        onEvent?(.wrote(id, value))
        try await perform("write \(id)", timeout: .seconds(10)) { peripheral?.writeValue(value, for: item, type: .withResponse) }
    }

    /// Calls the closure for each value that the handle sends by itself, until `removeListener`.
    func addListener(_ listener: @escaping (CharacteristicID, Data) -> Void) -> UUID {
        let token = UUID()
        listeners[token] = listener
        return token
    }

    func removeListener(_ token: UUID) { listeners[token] = nil }

    func addDisconnectHandler(_ handler: @escaping () -> Void) -> UUID {
        let token = UUID()
        disconnectHandlers[token] = handler
        return token
    }

    func removeDisconnectHandler(_ token: UUID) { disconnectHandlers[token] = nil }

    private func characteristic(_ id: CharacteristicID) throws -> CBCharacteristic {
        guard isConnected else { throw BrushError.notConnected }
        guard let item = characteristics[id] else { throw BrushError.missing(id) }
        return item
    }

    // MARK: Operations

    /// Starts an operation and waits for the delegate callback that finishes it, for the timeout or for cancellation.
    @discardableResult
    private func perform(_ key: String, timeout: Duration?, _ start: () -> Void) async throws -> Data {
        guard waiting[key] == nil else { throw BrushError.busy(key) }
        let timer = timeout.map { timeout in
            Task { [weak self] in
                try await Task.sleep(for: timeout)
                self?.finish(key, .failure(BrushError.timedOut(key)))
            }
        }
        defer { timer?.cancel() }
        return try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { continuation in
                guard !Task.isCancelled else { return continuation.resume(throwing: CancellationError()) }
                waiting[key] = continuation
                start()
            }
        } onCancel: {
            Task { @MainActor [weak self] in self?.finish(key, .failure(CancellationError())) }
        }
    }

    private func finish(_ key: String, _ result: Result<Data, any Error>) {
        waiting.removeValue(forKey: key)?.resume(with: result)
    }

    private func finish(_ key: String, error: (any Error)?) {
        finish(key, error.map { .failure($0) } ?? .success(Data()))
    }

    private func failAll(_ error: any Error) {
        for key in Array(waiting.keys) { finish(key, .failure(error)) }
    }
}

extension BrushLink: @preconcurrency CBCentralManagerDelegate {
    public func centralManagerDidUpdateState(_ central: CBCentralManager) {
        switch central.state {
        case .poweredOn: finish("power", error: nil)
        case .unauthorized where CBManager.authorization != .notDetermined: failAll(BrushError.notAllowed)
        case .poweredOff, .resetting:
            failAll(BrushError.bluetoothOff)
            // CoreBluetooth drops the connection without a disconnect callback.
            for handler in disconnectHandlers.values { handler() }
        case .unsupported: failAll(BrushError.unsupported)
        default: break
        }
    }

    public func centralManager(
        _: CBCentralManager, didDiscover found: CBPeripheral, advertisementData data: [String: Any], rssi: NSNumber
    ) {
        guard peripheral == nil else { return }
        peripheral = found
        onEvent?(.found(
            name: data[CBAdvertisementDataLocalNameKey] as? String ?? found.name ?? "", signal: rssi.intValue,
            manufacturerData: data[CBAdvertisementDataManufacturerDataKey] as? Data ?? Data()
        ))
        finish("find", error: nil)
    }

    public func centralManager(_: CBCentralManager, didConnect _: CBPeripheral) { finish("connect", error: nil) }

    public func centralManager(_: CBCentralManager, didFailToConnect _: CBPeripheral, error: (any Error)?) {
        finish("connect", error: error ?? BrushError.disconnected)
    }

    public func centralManager(_: CBCentralManager, didDisconnectPeripheral _: CBPeripheral, error: (any Error)?) {
        onEvent?(.disconnected(error))
        failAll(BrushError.disconnected)
        for handler in disconnectHandlers.values { handler() }
    }
}

extension BrushLink: @preconcurrency CBPeripheralDelegate {
    public func peripheral(_: CBPeripheral, didDiscoverServices error: (any Error)?) { finish("services", error: error) }

    public func peripheral(_: CBPeripheral, didDiscoverCharacteristicsFor service: CBService, error: (any Error)?) {
        finish("characteristics \(service.uuid)", error: error)
    }

    public func peripheral(_: CBPeripheral, didUpdateNotificationStateFor item: CBCharacteristic, error: (any Error)?) {
        finish("subscribe \(CharacteristicID(item.uuid))", error: error)
    }

    public func peripheral(_: CBPeripheral, didWriteValueFor item: CBCharacteristic, error: (any Error)?) {
        finish("write \(CharacteristicID(item.uuid))", error: error)
    }

    /// CoreBluetooth reports read answers and notifications the same way, so a notification that arrives
    /// during a read of the same characteristic counts as the answer.
    public func peripheral(_: CBPeripheral, didUpdateValueFor item: CBCharacteristic, error: (any Error)?) {
        let id = CharacteristicID(item.uuid)
        let value = item.value ?? Data()
        if waiting["read \(id)"] != nil {
            if error == nil { onEvent?(.read(id, value)) }
            finish("read \(id)", error.map { .failure($0) } ?? .success(value))
        } else if item.value != nil {
            onEvent?(.notified(id, value))
            for listener in listeners.values { listener(id, value) }
        }
    }
}
