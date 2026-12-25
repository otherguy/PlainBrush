import CoreBluetooth
import Foundation

// MARK: - Names

let philipsBase = "477EA600-A260-11E4-AE37-0002A5D5"
let sonicareServices = ["0001", "0002", "0004", "0005", "0006", "0007", "0008"].map { CBUUID(string: philipsBase + $0) }
let condorService = CBUUID(string: "E50BA3C0-AF04-4564-92AD-FEF019489DE6")

/// Last four digits for Philips and Bluetooth SIG identifiers, the first eight for all others.
func shortID(_ uuid: CBUUID) -> String {
    let text = uuid.uuidString.uppercased()
    if text.hasPrefix(philipsBase) { return String(text.suffix(4)) }
    return text.count == 4 ? text : String(text.prefix(8))
}

let characteristicNames: [String: String] = [
    "2A19": "battery %", "2A24": "model", "2A25": "serial", "2A26": "firmware", "2A27": "hardware",
    "2A28": "software", "2A29": "manufacturer", "2A23": "system id", "2A2A": "IEEE cert", "2A50": "PnP id",
    "4010": "handle state", "4020": "available routines", "4022": "routine ids", "4030": "active feature",
    "4040": "motor runtime s", "4050": "handle clock", "4070": "session id", "4080": "mode", "4082": "routine state",
    "4090": "brushing time s", "4091": "routine length s", "40A0": "quadpacer segment", "40B0": "intensity",
    "40C0": "easy-start stage", "40D0": "latest session id", "40D2": "session count", "40D5": "record type",
    "40E0": "selected session", "4100": "session data", "4110": "session control", "4120": "sensor enable",
    "4130": "sensor data", "4210": "head NFC version", "4220": "head type", "4230": "head serial",
    "4240": "head date", "4280": "head lifetime s", "4290": "head usage s", "42B0": "head NFC payload",
    "42C0": "head ring id", "4310": "persistent errors", "4320": "volatile errors", "4420": "settings bitmask",
]

extension Data {
    var hex: String { map { String(format: "%02x", $0) }.joined() }
    func littleEndian(_ range: Range<Int>) -> Int {
        guard count >= range.upperBound else { return -1 }
        return range.reversed().reduce(0) { $0 << 8 | Int(self[startIndex + $1]) }
    }
    func signed16(_ offset: Int) -> Int { Int(Int16(truncatingIfNeeded: littleEndian(offset..<offset + 2))) }
    static func littleEndian(_ value: Int, bytes: Int) -> Data {
        Data((0..<bytes).map { UInt8(truncatingIfNeeded: value >> (8 * $0)) })
    }
}

func propertyNames(_ p: CBCharacteristicProperties) -> [String] {
    let names: [(CBCharacteristicProperties, String)] = [
        (.read, "read"), (.write, "write"), (.writeWithoutResponse, "writeNoResponse"), (.notify, "notify"),
        (.indicate, "indicate"), (.notifyEncryptionRequired, "notifyEncrypted"),
    ]
    return names.filter { p.contains($0.0) }.map(\.1)
}

func describe(_ id: String, _ data: Data) -> String {
    switch id {
    case "2A24"..."2A29", "4240", "42B0":
        return String(decoding: data, as: UTF8.self).trimmingCharacters(in: .controlCharacters)
    case "4130": return describeSensorFrame(data)
    case _ where data.count <= 4 && !data.isEmpty: return String(data.littleEndian(0..<data.count))
    default: return ""
    }
}

func describeSensorFrame(_ d: Data) -> String {
    guard d.count >= 4 else { return "short frame" }
    let counter = d.littleEndian(2..<4)
    switch d.littleEndian(0..<2) {
    case 1 where d.count >= 7: return "#\(counter) pressure=\(d.signed16(4)) state=\(d[d.startIndex + 6])"
    case 2 where d.count >= 6: return "#\(counter) temperature=\(Double(d.signed16(4)) / 256)"
    case 4 where d.count >= 16: return "#\(counter) motion=\((0..<6).map { d.signed16(4 + 2 * $0) })"
    default: return "#\(counter) type=\(d.littleEndian(0..<2))"
    }
}

// MARK: - Log

/// Writes every event as one JSON line, and a readable line to standard output.
final class Capture {
    private let file: FileHandle
    private let clock = ISO8601DateFormatter()
    let path: String

    init(directory: String, command: String) throws {
        clock.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        try FileManager.default.createDirectory(atPath: directory, withIntermediateDirectories: true)
        let stamp = clock.string(from: Date()).prefix(19).replacingOccurrences(of: ":", with: "")
        path = "\(directory)/\(stamp)-\(command).jsonl"
        FileManager.default.createFile(atPath: path, contents: nil)
        file = try FileHandle(forWritingTo: URL(fileURLWithPath: path))
    }

    func record(_ event: String, _ fields: [String: Any] = [:], echo: String? = nil) {
        var line = fields
        line["event"] = event
        line["t"] = clock.string(from: Date())
        if let json = try? JSONSerialization.data(withJSONObject: line, options: [.sortedKeys, .withoutEscapingSlashes]) {
            file.write(json + Data("\n".utf8))
        }
        if let echo { print(echo) }
    }
}

// MARK: - Brush link

struct ProbeError: Error, CustomStringConvertible {
    let description: String
    init(_ text: String) { description = text }
}

@MainActor
final class Brush: NSObject, @preconcurrency CBCentralManagerDelegate, @preconcurrency CBPeripheralDelegate {
    let capture: Capture
    private var central: CBCentralManager!
    private(set) var peripheral: CBPeripheral?
    private(set) var characteristics: [String: CBCharacteristic] = [:]
    private var waiting: [String: CheckedContinuation<Data, Error>] = [:]
    private var advertisersSeen = Set<UUID>()
    /// Quiet identifiers go to the capture file only.
    var quiet: Set<String> = []
    var onNotify: ((String, Data) -> Void)?

    init(capture: Capture) {
        self.capture = capture
        super.init()
    }

    var otherAdvertisers: Int { advertisersSeen.count }
    var isConnected: Bool { peripheral?.state == .connected }

    /// Starts an operation and waits for the delegate callback that finishes it.
    @discardableResult
    private func perform(_ key: String, timeout: Double, _ start: () -> Void) async throws -> Data {
        guard waiting[key] == nil else { throw ProbeError("\(key) is already in progress") }
        let timer = Task { [weak self] in
            try await Task.sleep(for: .seconds(timeout))
            guard !Task.isCancelled else { return }
            self?.finish(key, error: ProbeError("\(key) timed out after \(Int(timeout)) s"))
        }
        defer { timer.cancel() }
        return try await withCheckedThrowingContinuation {
            waiting[key] = $0
            start()
        }
    }

    private func finish(_ key: String, error: Error?, value: Data = Data()) {
        waiting.removeValue(forKey: key)?.resume(with: error.map { .failure($0) } ?? .success(value))
    }

    // MARK: Steps

    func powerOn() async throws {
        try await perform("power", timeout: 300) {
            central = CBCentralManager(delegate: self, queue: .main, options: [CBCentralManagerOptionShowPowerAlertKey: false])
        }
    }

    func find(timeout: Double) async throws {
        if let linked = central.retrieveConnectedPeripherals(withServices: sonicareServices + [condorService]).first {
            capture.record("already-linked", ["name": linked.name ?? ""], echo: "The Mac already holds a link to \(linked.name ?? "a brush")")
            peripheral = linked
            return
        }
        defer { central.stopScan() }
        try await perform("find", timeout: timeout) {
            central.scanForPeripherals(withServices: nil, options: [CBCentralManagerScanOptionAllowDuplicatesKey: true])
        }
    }

    func connect() async throws {
        guard let peripheral else { throw ProbeError("no brush found") }
        peripheral.delegate = self
        try await perform("connect", timeout: 30) { central.connect(peripheral) }
        capture.record("connected", ["name": peripheral.name ?? ""], echo: "Connected to \(peripheral.name ?? "?")")
        try await perform("services", timeout: 20) { peripheral.discoverServices(nil) }
        for service in peripheral.services ?? [] {
            try await perform("chars:\(service.uuid)", timeout: 20) { peripheral.discoverCharacteristics(nil, for: service) }
            for item in service.characteristics ?? [] { characteristics[shortID(item.uuid)] = item }
        }
    }

    func disconnect() {
        if let peripheral { central.cancelPeripheralConnection(peripheral) }
    }

    private func characteristic(_ id: String) throws -> CBCharacteristic {
        guard isConnected else { throw ProbeError("the brush is not connected") }
        guard let item = characteristics[id] else { throw ProbeError("\(id) is not on this brush") }
        return item
    }

    func subscribe(_ id: String) async throws {
        let item = try characteristic(id)
        try await perform("notify:\(id)", timeout: 15) { peripheral?.setNotifyValue(true, for: item) }
    }

    func read(_ id: String) async throws -> Data {
        let item = try characteristic(id)
        return try await perform("read:\(id)", timeout: 15) { peripheral?.readValue(for: item) }
    }

    /// Session fetch, sensor stream and clock are the only values this probe can change.
    func write(_ id: String, _ value: Data) async throws {
        guard ["40D5", "40E0", "4110", "4120", "4050"].contains(id) else { throw ProbeError("writing \(id) is not allowed") }
        let item = try characteristic(id)
        capture.record("write", ["id": id, "hex": value.hex])
        try await perform("write:\(id)", timeout: 10) { peripheral?.writeValue(value, for: item, type: .withResponse) }
    }

    // MARK: Central delegate

    func centralManagerDidUpdateState(_ central: CBCentralManager) {
        switch central.state {
        case .poweredOn: finish("power", error: nil)
        case .unauthorized where CBManager.authorization != .notDetermined:
            finish("power", error: ProbeError("macOS denied Bluetooth access to SonicareProbe"))
        case .poweredOff: finish("power", error: ProbeError("Bluetooth is off"))
        case .unsupported: finish("power", error: ProbeError("Bluetooth LE is not supported here"))
        default: break
        }
    }

    func centralManager(_ central: CBCentralManager, didDiscover found: CBPeripheral, advertisementData data: [String: Any], rssi: NSNumber) {
        advertisersSeen.insert(found.identifier)
        guard peripheral == nil else { return }
        let name = (data[CBAdvertisementDataLocalNameKey] as? String) ?? found.name ?? ""
        let services = (data[CBAdvertisementDataServiceUUIDsKey] as? [CBUUID]) ?? []
        let company = (data[CBAdvertisementDataManufacturerDataKey] as? Data) ?? Data()
        let matches = name.lowercased().contains("sonicare") || name.contains("Philips OHC")
            || services.contains { sonicareServices.contains($0) || $0 == condorService }
        guard matches else { return }
        peripheral = found
        capture.record("found", ["name": name, "rssi": rssi, "services": services.map(\.uuidString), "manufacturer": company.hex],
                       echo: "Found \(name) at \(rssi) dBm, services \(services.map(shortID)), manufacturer data \(company.hex)")
        finish("find", error: nil)
    }

    func centralManager(_ central: CBCentralManager, didConnect _: CBPeripheral) { finish("connect", error: nil) }

    func centralManager(_ central: CBCentralManager, didFailToConnect _: CBPeripheral, error: Error?) {
        finish("connect", error: error ?? ProbeError("connection failed"))
    }

    func centralManager(_ central: CBCentralManager, didDisconnectPeripheral _: CBPeripheral, error: Error?) {
        capture.record("disconnected", ["error": error.map { "\($0)" } ?? ""], echo: "Disconnected\(error.map { ": \($0.localizedDescription)" } ?? "")")
        for key in Array(waiting.keys) { finish(key, error: ProbeError("the brush disconnected during \(key)")) }
    }

    // MARK: Peripheral delegate

    func peripheral(_: CBPeripheral, didDiscoverServices error: Error?) { finish("services", error: error) }

    func peripheral(_: CBPeripheral, didDiscoverCharacteristicsFor service: CBService, error: Error?) {
        finish("chars:\(service.uuid)", error: error)
    }

    func peripheral(_: CBPeripheral, didUpdateNotificationStateFor item: CBCharacteristic, error: Error?) {
        finish("notify:\(shortID(item.uuid))", error: error)
    }

    func peripheral(_: CBPeripheral, didWriteValueFor item: CBCharacteristic, error: Error?) {
        finish("write:\(shortID(item.uuid))", error: error)
    }

    func peripheral(_: CBPeripheral, didUpdateValueFor item: CBCharacteristic, error: Error?) {
        let id = shortID(item.uuid)
        let value = item.value ?? Data()
        let text = describe(id, value)
        // CoreBluetooth reports read answers and notifications the same way, so a notification
        // that arrives during a read of the same characteristic is logged as "read".
        if waiting["read:\(id)"] != nil {
            capture.record("read", ["id": id, "hex": value.hex, "text": text, "error": error.map { "\($0)" } ?? ""])
            finish("read:\(id)", error: error, value: value)
        } else if item.value != nil {
            capture.record("notify", ["id": id, "hex": value.hex, "text": text],
                           echo: quiet.contains(id) ? nil : "  ~ \(id) \(characteristicNames[id] ?? "?"): \(value.hex) \(text)")
            onNotify?(id, value)
        }
    }
}

// MARK: - Procedures

@MainActor
func readEverything(_ brush: Brush) async {
    // An active subscription keeps the link open, so subscribe before reading.
    // A651… is the firmware channel and 4140 has no known meaning.
    for (id, item) in brush.characteristics.sorted(by: { $0.key < $1.key })
    where !item.properties.isDisjoint(with: [.notify, .indicate]) && !id.hasPrefix("A651") && id != "4140" && id != "4130" {
        guard brush.isConnected else { return }
        do { try await brush.subscribe(id) } catch {
            brush.capture.record("subscribe-error", ["id": id, "error": "\(error)"], echo: "Subscribe \(id) failed: \(error)")
        }
    }
    for service in brush.peripheral?.services ?? [] {
        print("\nService \(shortID(service.uuid))")
        for item in service.characteristics ?? [] {
            guard brush.isConnected else { return }
            let id = shortID(item.uuid)
            let properties = propertyNames(item.properties)
            var fields: [String: Any] = ["service": shortID(service.uuid), "id": id, "uuid": item.uuid.uuidString, "properties": properties]
            var shown = "-"
            if item.properties.contains(.read) {
                do {
                    let value = try await brush.read(id)
                    let text = describe(id, value)
                    fields["hex"] = value.hex
                    fields["text"] = text
                    shown = "\(value.hex)  \(text)"
                } catch {
                    fields["error"] = "\(error)"
                    shown = "ERROR \(error.localizedDescription) \(error)"
                }
            }
            brush.capture.record("characteristic", fields,
                                 echo: "  \(id) [\(properties.joined(separator: ","))] \(characteristicNames[id] ?? "?"): \(shown)")
        }
    }
}

/// CRC-16 with polynomial 0x1021 and start value 0xFFFF.
func checksum(_ data: Data) -> Int {
    data.reduce(0xFFFF) { crc, byte in
        (0..<8).reduce(crc ^ Int(byte) << 8) { value, _ in (value << 1 ^ (value & 0x8000 != 0 ? 0x1021 : 0)) & 0xFFFF }
    }
}

/// The header that the brush sends on 40E0 names the session, the length and the checksum of the data that follows.
func matches(header: Data, session: Int, pieces: [Data]) -> Bool {
    let content = pieces.reduce(Data()) { $0 + $1.dropFirst() }
    return header.count >= 8 && header.littleEndian(0..<2) == session && header.littleEndian(2..<4) == content.count
        && header.littleEndian(6..<8) == checksum(content)
}

/// Fetches one stored record. Returns no pieces for a session that the brush does not keep,
/// and nil when there is no answer or the answer does not match its header.
@MainActor
func fetchRecord(_ brush: Brush, session: Int, type: Int) async throws -> [Data]? {
    var header = Data()
    var pieces: [Data] = []
    var status: Int?
    defer { brush.onNotify = nil }
    try await brush.write("40E0", .littleEndian(session, bytes: 2))
    try await brush.write("40D5", Data([UInt8(type)]))
    // The brush answers after the write to 4110. Anything earlier belongs to another transfer.
    brush.onNotify = { id, value in
        if id == "40E0" { header = value }
        if id == "4100" { pieces.append(value) }
        if id == "4110" { status = value.first.map(Int.init) ?? 0 }
    }
    try await brush.write("4110", Data([0]))
    let deadline = Date().addingTimeInterval(8)
    while status == nil, Date() < deadline, brush.isConnected { try await Task.sleep(for: .milliseconds(20)) }
    guard let status else {
        try await brush.write("4110", Data([2]))
        return nil
    }
    let valid = pieces.isEmpty || matches(header: header, session: session, pieces: pieces)
    brush.capture.record("record", ["session": session, "type": type, "status": status, "header": header.hex, "valid": valid,
                                    "pieces": pieces.map(\.hex)])
    return valid ? pieces : nil
}

@MainActor
func fetchSessions(_ brush: Brush, newest: Int) async throws {
    for id in ["40E0", "4100", "4110"] { try await brush.subscribe(id) }
    defer { await reset(brush, "40D5", Data([0])) }
    try await brush.write("40D5", Data([0]))
    let latest = try await brush.read("40D0").littleEndian(0..<2)
    print("\nLatest stored session: \(latest)")
    brush.quiet.formUnion(["40E0", "4100", "4110", "40D0", "40D2"])
    for session in stride(from: latest, through: max(1, latest - newest + 1), by: -1) {
        guard let pieces = try await fetchRecord(brush, session: session, type: 0) else {
            print("  #\(session): no valid answer")
            continue
        }
        guard let routine = pieces.first else {
            print("  #\(session): the brush keeps no record")
            continue
        }
        var line = "  #\(session): "
        if routine.count >= 13 {
            line += "clock \(routine.littleEndian(1..<5)), id \(routine.littleEndian(5..<7)), \(routine.littleEndian(7..<9)) s of "
                + "\(routine.littleEndian(9..<11)) s, mode \(routine[11]), intensity \(routine[12]), \(routine.count) bytes"
        } else {
            line += "unexpected record \(routine.hex)"
        }
        if session > latest - 5 {
            for type in [4, 5, 8] {
                let pieces = try await fetchRecord(brush, session: session, type: type)
                line += " | type \(type): \(pieces?.map(\.hex).joined(separator: "+") ?? "no valid answer")"
            }
        }
        print(line)
    }
}

/// Writes the idle value to a characteristic that the probe changed, and reports the result, also when it fails.
@MainActor
func reset(_ brush: Brush, _ id: String, _ value: Data) async {
    var result: String
    do {
        try await brush.write(id, value)
        result = "reset to \(try await brush.read(id).hex)"
    } catch { result = "NOT reset: \(error)" }
    brush.capture.record("reset", ["id": id, "text": result], echo: "\(id) \(result)")
}

/// Waits until the brush lists a session newer than `previous`. It does so when the brushing ends, which is
/// some time after the motor stops, because the brush first pauses.
@MainActor
func waitForSession(_ brush: Brush, after previous: Int, timeout: Double = 60) async throws {
    print("Waiting up to \(Int(timeout)) s for the brush to store the session.")
    let end = Date().addingTimeInterval(timeout)
    while Date() < end {
        let latest = try await brush.read("40D0").littleEndian(0..<2)
        if latest > previous { return }
        try await Task.sleep(for: .seconds(1))
    }
    print("The brush listed no new session.")
}

/// Tries each sensor bit alone for a few seconds, then streams all known sensors until the motor stops.
/// Returns whether the motor ran and stopped.
@MainActor
func streamSensors(_ brush: Brush, seconds: Double) async throws -> Bool {
    for id in ["4010", "4080", "4082", "4090", "4091", "40A0", "40B0", "40D0", "2A19", "4130"] { try await brush.subscribe(id) }
    let original = try await brush.read("4120")
    var running = try await brush.read("4010").first == 2
    brush.capture.record("stream-start", ["enable": original.hex, "running": running], echo: "Sensor enable was \(original.hex), motor running: \(running)")
    var frames: [Int: Int] = [:]
    var last: [Int: String] = [:]
    var stopped = false
    brush.quiet.insert("4130")
    brush.onNotify = { id, value in
        if id == "4010" {
            if running, value.first != 2 { stopped = true }
            running = value.first == 2
        }
        guard id == "4130" else { return }
        let type = value.littleEndian(0..<2)
        frames[type, default: 0] += 1
        last[type] = describeSensorFrame(value)
    }
    defer {
        brush.onNotify = nil
        await reset(brush, "4120", Data([0, 0]))
    }
    let end = Date().addingTimeInterval(seconds)
    for (mask, duration) in [(1, 6.0), (2, 6.0), (4, 4.0), (64, 4.0), (7, seconds)] {
        guard brush.isConnected, !stopped else { break }
        frames = [:]
        last = [:]
        try await brush.write("4120", .littleEndian(mask, bytes: 2))
        let start = Date()
        while Date().timeIntervalSince(start) < duration, Date() < end, brush.isConnected, !stopped {
            try await Task.sleep(for: .milliseconds(100))
        }
        let elapsed = Date().timeIntervalSince(start)
        let summary = "mask \(mask), \(String(format: "%.1f", elapsed)) s: frames by type \(frames), last \(last.sorted { $0.key < $1.key }.map(\.value))"
        brush.capture.record("mask-summary", ["mask": mask, "text": summary], echo: summary)
    }
    return stopped
}

/// Shows mode, target time, segment and brush head whenever they change. Writes nothing.
/// Ends when the motor stops after a run of at least 20 s, and returns whether that happened.
@MainActor
func watchHandle(_ brush: Brush, seconds: Double) async throws -> Bool {
    let ids = ["4010", "4080", "4082", "4090", "4091", "40A0", "40B0", "4230"]
    for id in ids { try await brush.subscribe(id) }
    brush.quiet.formUnion(ids)
    var previous: [String: Data] = [:]
    var motorStart: Date?
    var announced = false
    let end = Date().addingTimeInterval(seconds)
    while Date() < end, brush.isConnected {
        for id in ["4010", "4080", "4091", "40A0", "40B0", "4220", "4230", "4280", "4290", "42C0", "4420"] {
            let value = try await brush.read(id)
            guard previous.updateValue(value, forKey: id) != value else { continue }
            brush.capture.record("watch", ["id": id, "hex": value.hex, "text": describe(id, value)],
                                 echo: "  \(id) \(characteristicNames[id] ?? "?"): \(value.hex) \(describe(id, value))")
        }
        let running = previous["4010"]?.first == 2
        let elapsed = motorStart.map { Date().timeIntervalSince($0) } ?? 0
        if running, motorStart == nil { motorStart = Date() }
        if running, elapsed >= 45, !announced {
            announced = true
            print("The motor has run for 45 s.")
        }
        if !running {
            if elapsed >= 20 { return true }
            motorStart = nil
        }
        try await Task.sleep(for: .milliseconds(300))
    }
    return false
}

@MainActor
func setClock(_ brush: Brush) async throws {
    let before = try await brush.read("4050").littleEndian(0..<4)
    let now = Int(Date().timeIntervalSince1970)
    brush.capture.record("clock-before", ["brush": before, "mac": now], echo: "Brush clock \(before), Mac clock \(now), difference \(now - before) s")
    try await brush.write("4050", .littleEndian(Int(Date().timeIntervalSince1970), bytes: 4))
    let after = try await brush.read("4050").littleEndian(0..<4)
    let macAfter = Int(Date().timeIntervalSince1970)
    brush.capture.record("clock-after", ["brush": after, "mac": macAfter], echo: "Brush clock is now \(after), Mac clock \(macAfter)")
}

// MARK: - Entry

// Standard output is a file under run.sh, which is fully buffered by default.
setvbuf(stdout, nil, _IOLBF, 0)

let arguments = Array(CommandLine.arguments.dropFirst())
func option(_ name: String) -> String? {
    guard let index = arguments.firstIndex(of: "--\(name)"), index + 1 < arguments.count else { return nil }
    return arguments[index + 1]
}
func option(_ name: String, default fallback: Double) -> Double { option(name).flatMap(Double.init) ?? fallback }
let usage = """
usage: sonicare-probe <command> [options] [--out <capture folder>]
  scan      look for a brush            --wait 60
  dump      read every characteristic   --sessions 10
  live      stream while brushing, then fetch sessions   --seconds 180 --sessions 10 --set-clock 0
  watch     show mode, target time and brush head as they change, then fetch sessions   --seconds 300 --sessions 2
  clock     set the brush clock to the Mac clock
"""
guard let command = arguments.first, ["scan", "dump", "live", "watch", "clock"].contains(command) else {
    print(usage)
    exit(64)
}
let captureDirectory = option("out") ?? "captures"

Task { @MainActor in
    do {
        let capture = try Capture(directory: captureDirectory, command: command)
        print("Capture file: \(capture.path)")
        let brush = Brush(capture: capture)
        try await brush.powerOn()
        print("Bluetooth is ready. Waiting for the brush.")
        do { try await brush.find(timeout: option("wait", default: 60)) } catch {
            print("No brush found. Other Bluetooth devices seen: \(brush.otherAdvertisers)")
            exit(2)
        }
        if command == "scan" { exit(0) }
        try await brush.connect()
        if command == "clock" { try await setClock(brush) }
        if command == "watch" {
            let previous = try await brush.read("40D0").littleEndian(0..<2)
            if try await watchHandle(brush, seconds: option("seconds", default: 300)) {
                try await waitForSession(brush, after: previous)
            }
            try await fetchSessions(brush, newest: Int(option("sessions", default: 2)))
        }
        if command == "dump" {
            await readEverything(brush)
            let sessions = Int(option("sessions", default: 10))
            if sessions > 0 { try await fetchSessions(brush, newest: sessions) }
        }
        if command == "live" {
            let previous = try await brush.read("40D0").littleEndian(0..<2)
            if try await streamSensors(brush, seconds: option("seconds", default: 180)) {
                try await waitForSession(brush, after: previous)
            }
            try await fetchSessions(brush, newest: Int(option("sessions", default: 10)))
            if option("set-clock", default: 0) == 1 { try await setClock(brush) }
        }
        brush.disconnect()
        try await Task.sleep(for: .milliseconds(500))
        exit(0)
    } catch {
        print("FAILED: \(error)")
        exit(1)
    }
}
RunLoop.main.run()
