import BrushKit
import CoreBluetooth
import Foundation

@main
@MainActor
struct Probe {
    static let usage = """
    usage: sonicare-probe <command> [options] [--out <capture folder>]
      scan      look for a brush                      --wait 60
      dump      read every value and the sessions     --wait 60 --sessions 10
      monitor   follow the brush as the app does      --seconds 300 --sessions 2
                This also sets the clock of the brush, as the app does.
      report    print the report of the app about it  --wait 60
    """

    static func main() async {
        // Standard output is a file under run.sh, which is fully buffered by default.
        setvbuf(stdout, nil, _IOLBF, 0)
        let arguments = Array(CommandLine.arguments.dropFirst())
        func option(_ name: String) -> String? {
            guard let index = arguments.firstIndex(of: "--\(name)"), index + 1 < arguments.count else { return nil }
            return arguments[index + 1]
        }
        func option(_ name: String, default fallback: Int) -> Int { option(name).flatMap(Int.init) ?? fallback }

        guard let command = arguments.first, ["scan", "dump", "monitor", "report"].contains(command) else {
            print(usage)
            exit(64)
        }
        do {
            let capture = try Capture(directory: option("out") ?? "captures", command: command)
            print("Capture file: \(capture.path)")
            let link = BrushLink()
            link.onEvent = { capture.record($0) }
            if command == "monitor" {
                await monitor(link, seconds: option("seconds", default: 300), sessions: option("sessions", default: 2))
                exit(0)
            }
            try await link.powerOn()
            print("Bluetooth is ready. Waiting for the brush.")
            try await link.find(nil, timeout: .seconds(option("wait", default: 60)))
            if command == "dump" {
                try await link.connect(timeout: .seconds(30))
                try await dump(link, capture: capture, sessions: option("sessions", default: 10))
                link.disconnect()
                try await Task.sleep(for: .milliseconds(500))
            }
            if command == "report", let handle = link.identifier {
                let recording = try await BrushRecording.record(handle, over: link) { print("Stage: \($0)") }
                print(Report(about: recording, software: "sonicare-probe").data)
            }
            exit(0)
        } catch {
            print("FAILED: \(error)")
            exit(1)
        }
    }

    /// Runs the monitor of the app and prints each change.
    static func monitor(_ link: BrushLink, seconds: Int, sessions count: Int) async {
        let monitor = BrushMonitor(link: link)
        var newestSaved: Int?
        let store = BrushMonitor.Store(
            newestSaved: { _ in newestSaved ?? monitor.reading.newestSession.map { max(0, $0 - count) } },
            save: { sessions in
                newestSaved = sessions.first?.number ?? newestSaved
                for session in sessions { print(summary(of: session, on: monitor.reading.model)) }
            },
            keep: { _ in }
        )
        let run = Task { await monitor.run(handle: nil, store: store) }
        let end = ContinuousClock.now + .seconds(seconds)
        var shown = ""
        while ContinuousClock.now < end {
            let line = summary(of: monitor.reading, status: monitor.status)
            if line != shown { print(line) }
            shown = line
            try? await Task.sleep(for: .milliseconds(200))
        }
        run.cancel()
        await run.value
        try? await Task.sleep(for: .milliseconds(500))
    }

    static func summary(of reading: HandleReading, status: BrushMonitor.Status) -> String {
        guard status == .connected else { return "\(status)" }
        var parts = [
            "battery \(reading.battery ?? -1) %", reading.mode?.rawValue ?? "unknown mode",
            reading.intensity.map { "\($0)" } ?? "unknown intensity"
        ]
        if let head = reading.head {
            parts.append("\(head.product?.name ?? "unknown head"), \(head.sessionsLeft) of \(head.sessionLimit) sessions left")
        } else {
            parts.append(reading.hasNoHead ? "no head" : "head not read yet")
        }
        if reading.isBrushing {
            parts.append("\(reading.elapsed ?? 0) of \(reading.length ?? 0) s, segment \(reading.segment ?? 0) of \(reading.segmentCount)")
            if let pressure = reading.pressure { parts.append(pressure.isTooHigh ? "TOO MUCH PRESSURE" : "pressure ok") }
        } else {
            parts.append(reading.state.map { "\($0)" } ?? "unknown state")
        }
        return parts.joined(separator: " | ")
    }

    static func summary(of session: StoredSession, on model: BrushModel?) -> String {
        let parts = [
            session.startedAt?.formatted(date: .abbreviated, time: .standard) ?? "date unknown",
            "\(session.duration) of \(session.target) s",
            model.flatMap { session.mode(on: $0) }?.rawValue ?? "unknown mode",
            session.pressureSeconds.map { "\($0) s too much pressure" } ?? "no pressure record",
            session.head.map { "ring \($0.ringID), \($0.useSeconds) s used" } ?? "no head record"
        ]
        return "  #\(session.number): \(parts.joined(separator: " | "))"
    }

    /// Reads every characteristic, also those that BrushKit does not use, for handles that nobody has tested.
    static func dump(_ link: BrushLink, capture: Capture, sessions count: Int) async throws {
        let items = link.services.flatMap { service in service.characteristics.map { (service, $0) } }
        // An active subscription keeps the link open. A651… is the firmware channel and 4140 has no known meaning.
        for (_, item) in items where !item.properties.isDisjoint(with: [.notify, .indicate]) {
            let id = item.id
            guard !id.rawValue.hasPrefix("A651"), id != "4140", id != .sensorData else { continue }
            do { try await link.subscribe(id) } catch { print("Subscribe \(id) failed: \(error)") }
        }
        for (service, item) in items where item.properties.contains(.read) {
            let id = item.id
            let label = "  \(service.id) \(id) \(characteristicNames[id] ?? "?")"
            do {
                let data = try await link.read(id)
                print("\(label): \(data.hex)  \(describe(id, data))")
            } catch {
                guard link.isConnected else { throw error }
                print("\(label): \(error)")
                capture.record("read-error", ["id": id.rawValue, "error": "\(error)"])
            }
        }
        guard count > 0, link.has(.recordType), let newest = try await link.read(.newestSession).littleEndian(0 ..< 2) else { return }
        let model = await BrushModel.numbered(try link.read(.modelNumber).text)
        let clock = try await link.readClock()
        try await link.subscribeToMemory()
        var sessions: [StoredSession] = []
        // Also after a lost connection.
        defer {
            sessions.setDates(with: clock)
            for session in sessions { print(summary(of: session, on: model)) }
        }
        for number in stride(from: newest, to: max(0, newest - count), by: -1) {
            do {
                if let session = try await link.session(number) {
                    sessions.append(session)
                } else {
                    print("Session \(number): no record")
                }
            } catch BrushError.unreadable {
                print("Session \(number): unreadable record")
            }
        }
        try await link.endMemoryAccess()
    }
}
