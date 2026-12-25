import BrushKit
import Foundation

/// Writes everything that happens on the link as one JSON line per event.
@MainActor
final class Capture {
    let path: String
    private let file: FileHandle
    private let clock = Date.ISO8601FormatStyle(includingFractionalSeconds: true)

    init(directory: String, command: String) throws {
        try FileManager.default.createDirectory(atPath: directory, withIntermediateDirectories: true)
        let stamp = Date.now.formatted(.iso8601.timeSeparator(.omitted).timeZoneSeparator(.omitted))
        path = "\(directory)/\(stamp)-\(command).jsonl"
        FileManager.default.createFile(atPath: path, contents: nil)
        file = try FileHandle(forWritingTo: URL(filePath: path))
    }

    func record(_ event: String, _ fields: [String: Any] = [:]) {
        var line = fields
        line["event"] = event
        line["t"] = Date.now.formatted(clock)
        if let json = try? JSONSerialization.data(withJSONObject: line, options: [.sortedKeys, .withoutEscapingSlashes]) {
            file.write(json + Data("\n".utf8))
        }
    }

    func record(_ event: BrushLink.Event) {
        switch event {
        case let .found(name, signal, manufacturerData):
            print("Found \(name) at \(signal) dBm")
            record("found", ["name": name, "rssi": signal, "manufacturer": manufacturerData.hex])
        case let .connected(name):
            print("Connected to \(name)")
            record("connected", ["name": name])
        case let .disconnected(error):
            print("Disconnected\(error.map { ": \($0.localizedDescription)" } ?? "")")
            record("disconnected", ["error": error.map { "\($0)" } ?? ""])
        case let .read(id, data): record("read", ["id": id.rawValue, "hex": data.hex, "text": describe(id, data)])
        case let .notified(id, data): record("notify", ["id": id.rawValue, "hex": data.hex, "text": describe(id, data)])
        case let .wrote(id, data): record("write", ["id": id.rawValue, "hex": data.hex])
        case let .transferred(session, type, header, pieces, status):
            record("record", [
                "session": session, "type": type, "header": header.hex, "pieces": pieces.map(\.hex), "status": status ?? -1
            ])
        }
    }
}

let characteristicNames: [CharacteristicID: String] = [
    "2A19": "battery %", "2A24": "model", "2A25": "serial", "2A26": "firmware", "2A27": "hardware",
    "2A28": "software", "2A29": "manufacturer", "2A23": "system id", "2A2A": "IEEE cert", "2A50": "PnP id",
    "4010": "handle state", "4020": "available routines", "4022": "routine ids", "4030": "active feature",
    "4040": "motor runtime s", "4050": "handle clock", "4070": "session id", "4080": "mode", "4082": "routine state",
    "4090": "brushing time s", "4091": "routine length s", "40A0": "quadpacer segment", "40B0": "intensity",
    "40C0": "easy-start stage", "40D0": "latest session id", "40D2": "session count", "40D5": "record type",
    "40E0": "selected session", "4100": "session data", "4110": "session control", "4120": "sensor enable",
    "4130": "sensor data", "4210": "head NFC version", "4220": "head type", "4230": "head serial",
    "4240": "head date", "4280": "head lifetime s", "4290": "head usage s", "42B0": "head NFC payload",
    "42C0": "head ring id", "4310": "persistent errors", "4320": "volatile errors", "4420": "settings bitmask"
]

func describe(_ id: CharacteristicID, _ data: Data) -> String {
    switch id.rawValue {
    case "2A24" ... "2A29", "4240", "42B0": (String(bytes: data, encoding: .utf8) ?? "").trimmingCharacters(in: .controlCharacters)
    case "4130": describeSensorFrame(data)
    case _ where (1 ... 4).contains(data.count): data.littleEndian(0 ..< data.count).map(String.init) ?? ""
    default: ""
    }
}

private func describeSensorFrame(_ frame: Data) -> String {
    guard let type = frame.littleEndian(0 ..< 2), let counter = frame.littleEndian(2 ..< 4) else { return "short frame" }
    let values = stride(from: 4, to: frame.count - 1, by: 2).compactMap { frame.signed16(at: $0) }
    return switch type {
    case 1: "#\(counter) pressure=\(values.first ?? 0) state=\(frame.littleEndian(6 ..< 7) ?? 0)"
    case 2: "#\(counter) temperature=\(Double(values.first ?? 0) / 256)"
    case 4: "#\(counter) motion=\(values)"
    default: "#\(counter) type=\(type)"
    }
}
