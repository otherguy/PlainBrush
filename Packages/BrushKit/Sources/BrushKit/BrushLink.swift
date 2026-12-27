#if canImport(CoreBluetooth)
import CoreBluetooth
import Foundation

/// A connection to a handle over Bluetooth.
@MainActor
public final class BrushLink: NSObject, HandleConnection {
    /// The service that a handle advertises while it is awake.
    public static let advertisedService = CBUUID(string: CharacteristicID.philipsBase + "0001")

    public var onEvent: ((ConnectionEvent) -> Void)?
    public var onDisconnect: (() -> Void)?
    public let recordTimeout = Duration.seconds(8)

    private var central: CBCentralManager?
    private var peripheral: CBPeripheral?
    /// The only handle to accept, or nil for any handle.
    private var wanted: UUID?
    private var characteristics: [CharacteristicID: CBCharacteristic] = [:]
    private var waiting: [String: CheckedContinuation<Data, any Error>] = [:]
    private var listeners: [UUID: (CharacteristicID, Data) -> Void] = [:]
    /// The handle to listen to, and what to do with its broadcasts.
    private var listening: (handle: UUID, onBroadcast: (Broadcast) -> Void)?

    public var isConnected: Bool { peripheral?.state == .connected }
    /// The selected handle.
    public var identifier: UUID? { peripheral?.identifier }

    public var services: [HandleService] {
        (peripheral?.services ?? []).map { service in
            HandleService(id: CharacteristicID(service.uuid), characteristics: (service.characteristics ?? []).map {
                HandleCharacteristic(id: CharacteristicID($0.uuid), properties: $0.properties.names)
            })
        }
    }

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
    public func find(_ identifier: UUID?, timeout: Duration?) async throws {
        guard let central else { throw BrushError.notConnected }
        wanted = identifier
        peripheral = if let identifier {
            central.retrievePeripherals(withIdentifiers: [identifier]).first
        } else {
            central.retrieveConnectedPeripherals(withServices: [Self.advertisedService]).first
        }
        guard peripheral == nil else { return }
        defer { scan() }
        try await perform("find", timeout: timeout) { central.scanForPeripherals(withServices: [Self.advertisedService]) }
    }

    public func broadcasts(of identifier: UUID, for duration: Duration, endsWithFirst: Bool) async throws -> [Broadcast] {
        var broadcasts: [Broadcast] = []
        try startListening(to: identifier) { broadcasts.append($0) }
        defer { stopListening() }
        let end = ContinuousClock.now + duration
        while end > .now, !endsWithFirst || broadcasts.isEmpty {
            try await Task.sleep(until: min(end, .now + .milliseconds(100)))
        }
        // A handle can send its name and its services in two parts, one directly after the other.
        if endsWithFirst { try await Task.sleep(for: .milliseconds(250)) }
        return broadcasts
    }

    public func startListening(to identifier: UUID, _ onBroadcast: @escaping (Broadcast) -> Void) throws {
        guard central != nil else { throw BrushError.notConnected }
        listening = (identifier, onBroadcast)
        scan()
    }

    public func stopListening() {
        listening = nil
        scan()
    }

    /// Scans for broadcasts as long as something listens to them.
    private func scan() {
        if listening != nil {
            central?.scanForPeripherals(withServices: nil, options: [CBCentralManagerScanOptionAllowDuplicatesKey: true])
        } else {
            central?.stopScan()
        }
    }

    /// Connects and lists all characteristics. Without a timeout it waits until the handle wakes up.
    public func connect(timeout: Duration?) async throws {
        guard let central, let peripheral else { throw BrushError.notConnected }
        peripheral.delegate = self
        characteristics = [:]
        try await perform("connect", timeout: timeout) { central.connect(peripheral) }
        onEvent?(.connected(name: peripheral.name ?? ""))
        try await perform("services", timeout: .seconds(20)) { peripheral.discoverServices(nil) }
        for service in peripheral.services ?? [] {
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
        // A Kids handle lists its newest session, but does not report a new one.
        guard !item.properties.isDisjoint(with: [.notify, .indicate]) else { throw BrushError.missing(id) }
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

    public func addListener(_ listener: @escaping (CharacteristicID, Data) -> Void) -> UUID {
        let token = UUID()
        listeners[token] = listener
        return token
    }

    public func removeListener(_ token: UUID) { listeners[token] = nil }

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
        case .poweredOn:
            // CoreBluetooth ends a scan when Bluetooth turns off or restarts.
            if listening != nil { scan() }
            finish("power", error: nil)
        case .unauthorized where CBManager.authorization != .notDetermined: failAll(BrushError.notAllowed)
        case .poweredOff, .resetting:
            // CoreBluetooth drops the connection without a disconnect callback, and the peripheral is no longer valid.
            peripheral = nil
            failAll(BrushError.bluetoothOff)
            onDisconnect?()
        case .unsupported: failAll(BrushError.unsupported)
        default: break
        }
    }

    public func centralManager(
        _: CBCentralManager, didDiscover found: CBPeripheral, advertisementData data: [String: Any], rssi: NSNumber
    ) {
        if let listening {
            if listening.handle == found.identifier { listening.onBroadcast(Broadcast(data)) }
            return
        }
        guard peripheral == nil, wanted == nil || wanted == found.identifier else { return }
        peripheral = found
        onEvent?(.found(
            name: data[CBAdvertisementDataLocalNameKey] as? String ?? found.name ?? "", signal: rssi.intValue,
            manufacturerData: data[CBAdvertisementDataManufacturerDataKey] as? Data ?? Data()
        ))
        finish("find", error: nil)
    }

    // The answer of a handle can arrive after the app has selected another one.

    public func centralManager(_: CBCentralManager, didConnect peripheral: CBPeripheral) {
        guard peripheral === self.peripheral else { return }
        finish("connect", error: nil)
    }

    public func centralManager(_: CBCentralManager, didFailToConnect peripheral: CBPeripheral, error: (any Error)?) {
        guard peripheral === self.peripheral else { return }
        finish("connect", error: error ?? BrushError.disconnected)
    }

    public func centralManager(_: CBCentralManager, didDisconnectPeripheral peripheral: CBPeripheral, error: (any Error)?) {
        guard peripheral === self.peripheral else { return }
        onEvent?(.disconnected(error))
        failAll(BrushError.disconnected)
        onDisconnect?()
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

public extension CharacteristicID {
    init(_ uuid: CBUUID) {
        let text = uuid.uuidString.uppercased()
        rawValue = text.hasPrefix(Self.philipsBase) ? String(text.suffix(4)) : text
    }
}

private extension Broadcast {
    init(_ data: [String: Any]) {
        name = data[CBAdvertisementDataLocalNameKey] as? String
        services = (data[CBAdvertisementDataServiceUUIDsKey] as? [CBUUID] ?? []).map { CharacteristicID($0) }
        manufacturerData = data[CBAdvertisementDataManufacturerDataKey] as? Data ?? Data()
        for (id, value) in data[CBAdvertisementDataServiceDataKey] as? [CBUUID: Data] ?? [:] { serviceData[CharacteristicID(id)] = value }
    }
}

private extension CBCharacteristicProperties {
    var names: Set<HandleCharacteristic.Property> {
        let pairs: [(CBCharacteristicProperties, HandleCharacteristic.Property)] = [
            (.read, .read), (.write, .write), (.writeWithoutResponse, .quickWrite), (.notify, .notify), (.indicate, .indicate)
        ]
        return Set(pairs.filter { contains($0.0) }.map(\.1))
    }
}
#endif
