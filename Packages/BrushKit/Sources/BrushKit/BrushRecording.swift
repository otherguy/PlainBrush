import Foundation

/// What a brush says over Bluetooth, also one that this version cannot show. The recording writes no value to the brush.
public struct BrushRecording: Sendable {
    public enum Stage: Sendable { case searching, reading, listening }

    /// A value that the brush sent by itself.
    struct Sent {
        var time = ContinuousClock.now
        let value: Data
    }

    var start = ContinuousClock.now
    var broadcasts: [Broadcast] = []
    /// Empty when the brush did not connect.
    var services: [HandleService] = []
    var values: [CharacteristicID: Data] = [:]
    /// What the brush sent by itself during the recording, without repetitions.
    var sent: [CharacteristicID: [Sent]] = [:]
    /// The values that the app asked for. The brush does not answer all requests.
    private var asked: Set<CharacteristicID> = []
    private var endedEarly = false
    /// Why the brush did not connect.
    private var failure: String?

    /// The firmware channels of Sonicare and Oral-B, and a value of Sonicare without a known meaning.
    private static let unwanted = ["A651", "A0F0FF8", "4140"]

    /// Gives the brush less than a minute to wake up. The user can cancel the task at any time.
    @MainActor
    public static func record(
        _ handle: UUID, over link: any HandleConnection, listening: Duration = .seconds(15), onStage: (Stage) -> Void
    ) async throws -> Self {
        var recording = Self()
        defer { link.disconnect() }
        onStage(.searching)
        try await link.powerOn()
        // An Oral-B sends its data this way, and a brush sends nothing this way while it is connected. A Sonicare that nobody
        // moves can be asleep 8 seconds after its last connection, so connect as soon as it was heard.
        recording.broadcasts = try await link.broadcasts(of: handle, for: .seconds(8), endsWithFirst: true)
        do {
            try await link.find(handle, timeout: .seconds(10))
            try await link.connect(timeout: .seconds(30))
        } catch where !recording.broadcasts.isEmpty && !(error is CancellationError) {
            recording.failure = "\(error)"
            link.disconnect()
            onStage(.listening)
            recording.broadcasts += try await link.broadcasts(of: handle, for: listening, endsWithFirst: false)
            return recording
        }
        onStage(.reading)
        recording.services = link.services

        let listener = link.addListener { id, value in
            if recording.sent[id]?.contains(where: { $0.value == value }) != true { recording.sent[id, default: []].append(Sent(value: value)) }
        }
        defer { link.removeListener(listener) }
        @MainActor func forEach(_ properties: Set<HandleCharacteristic.Property>, _ body: (CharacteristicID) async throws -> Void) async {
            // A brush can leave each request without an answer.
            let limit = ContinuousClock.now + .seconds(60)
            for item in recording.services.flatMap(\.characteristics) where !item.properties.isDisjoint(with: properties) {
                guard link.isConnected, limit > .now, !Task.isCancelled else { return }
                // A brush can refuse some values. The report then says that there is no answer.
                try? await body(item.id)
            }
        }
        // A Sonicare ends a connection without a subscription after a few seconds, so subscribe first.
        await forEach([.notify, .indicate]) { id in
            if !unwanted.contains(where: id.rawValue.hasPrefix) { try await link.subscribe(id) }
        }
        await forEach([.read]) { id in
            recording.asked.insert(id)
            recording.values[id] = try await link.read(id)
        }
        try Task.checkCancellation()
        onStage(.listening)
        let end = ContinuousClock.now + listening
        while link.isConnected, end > .now { try await Task.sleep(for: min(listening, .milliseconds(250))) }
        if !link.isConnected {
            recording.endedEarly = true
            // An Oral-B can end the connection when the brushing starts. It then sends its live data in broadcasts.
            recording.broadcasts += try await link.broadcasts(of: handle, for: max(.zero, ContinuousClock.now.duration(to: end)), endsWithFirst: false)
        }
        try Task.checkCancellation()
        return recording
    }

    // MARK: Text

    /// A part of the Bluetooth name of a brush, and its brand.
    private static let brands = [("Sonicare", "Philips Sonicare"), ("Oral-B", "Oral-B"), ("Oclean", "Oclean"), ("LFTB", "Laifen")]

    /// Nil when both are unknown. The whole Bluetooth name or model text can identify the user or the brush, so this has only
    /// the brand, and the model number of a Sonicare.
    var brandAndModel: String? {
        let names = broadcasts.compactMap(\.name)
        let brand = Self.brands.first { part, _ in names.contains { $0.localizedCaseInsensitiveContains(part) } }?.1
        let model = values[.modelNumber]?.text.prefixMatch(of: /HX[0-9]{2}[0-9A-Z]{2}/).map { String($0.output) }
        let parts = [brand, model].compactMap(\.self)
        return parts.isEmpty ? nil : parts.joined(separator: " ")
    }

    /// The recording as text. It leaves out the values that are known to identify the user or the brush, or to tell when the
    /// user brushed. `withLastBrushing` adds the values in `lastBrushing`.
    func text(software: String, withLastBrushing: Bool = false) -> String {
        let hidden = withLastBrushing ? Self.personal : Self.personal.union(Self.lastBrushing)
        let secrets = secrets(in: hidden)
        func show(_ value: Data, of id: CharacteristicID) -> String {
            let isHidden = hidden.contains(id) || secrets.contains { value.firstRange(of: $0) != nil }
            let isText = value.count > 3 && value.allSatisfy { (0x20 ... 0x7E).contains($0) }
            let readable = isText ? "\(value.hex) \"\(value.text)\"" : value.hex
            let content = isHidden ? Self.hidden(value) : readable
            guard id == .oralBSession else { return content }
            // Whether the app can read the last session of this Oral-B, also when the text leaves out the session.
            let session = StoredSession(oralB: value, clock: ClockReading(oralB: Data(), at: .now))
            return content + (session == nil ? ", no session" : ", a session")
        }

        var lines = ["App: \(software)"]
        for name in Set(broadcasts.compactMap(\.name)).sorted() { lines.append("Name: \(name.withoutNumber)") }
        if broadcasts.isEmpty { lines.append("No broadcast") }
        for broadcast in broadcasts.uniqued(by: \.content).prefix(10) { lines += describe(broadcast) }
        if services.isEmpty { lines.append("No connection" + (failure.map { ": \($0)" } ?? "")) }
        if endedEarly { lines.append("The connection ended early") }
        for service in services {
            lines.append("Service \(service.id)")
            for item in service.characteristics {
                let properties = HandleCharacteristic.Property.allCases.filter(item.properties.contains).map(\.rawValue)
                let answer = values[item.id].map { show($0, of: item.id) } ?? (asked.contains(item.id) ? "no answer" : "not read")
                let value = item.properties.contains(.read) ? ": \(answer)" : ""
                lines.append("  \(item.id) (\(properties.joined(separator: ", ")))\(value)")
                lines += (sent[item.id] ?? []).prefix(10).map { "    sent after \(seconds($0.time)): \(show($0.value, of: item.id))" }
            }
        }
        return lines.joined(separator: "\n") + "\n"
    }

    private func describe(_ broadcast: Broadcast) -> [String] {
        var lines = ["Broadcast after \(seconds(broadcast.time))"]
        if !broadcast.services.isEmpty { lines.append("  services: \(broadcast.services.map(\.rawValue).joined(separator: ", "))") }
        let data = broadcast.manufacturerData
        if !data.isEmpty { lines.append("  manufacturer data: \(broadcast.hasHiddenData ? Self.hidden(data) : data.hex)") }
        for (id, data) in broadcast.serviceData.sorted(by: { $0.key.rawValue < $1.key.rawValue }) {
            lines.append("  service data \(id): \(Self.hidden(data))")
        }
        return lines
    }

    private func seconds(_ time: ContinuousClock.Instant) -> String { String(format: "%.1f s", start.duration(to: time) / .seconds(1)) }

    // MARK: Privacy

    /// Serial number, Bluetooth address, chip ID, clock, and the brushings that the brush has sent or saved. The clock and the
    /// last session of an Oral-B are in `lastBrushing`. The values with a whole UUID are of Oclean.
    private static let personal: Set<CharacteristicID> = [
        .serialNumber, "2A23", "2A0F", "2A2B", .clock, .headChip, .selectedSession, .sessionData,
        .oralBAddress, .oralB("FF03"), .oralB("FF2E"),
        "5F78DF94-798C-46F5-990A-855B673FBB86", "5F78DF94-798C-46F5-990A-855B673FBB90", "6C290D2E-1C03-ACA1-AB48-A9B908BAE79E"
    ]

    /// The last session of an Oral-B, and its clock with the time zone, which gives the session a date.
    private static let lastBrushing: Set<CharacteristicID> = [.oralBSession, .oralBClock, .oralB("FF23")]

    /// No Sonicare has one, because it gives a session only after a write.
    var hasLastBrushing: Bool { values[.oralBSession] != nil }

    /// The content of the hidden values, to find it inside other values.
    private func secrets(in hidden: Set<CharacteristicID>) -> [Data] {
        var secrets = hidden.compactMap { values[$0] } + hidden.flatMap { sent[$0] ?? [] }.map(\.value)
        for broadcast in broadcasts {
            secrets += (broadcast.hasHiddenData ? [broadcast.manufacturerData] : []) + broadcast.serviceData.values
            if let number = broadcast.name?.number { secrets.append(Data(number.utf8)) }
        }
        // A system ID is the Bluetooth address with two more bytes in the middle.
        if let system = values["2A23"], system.count == 8 { secrets.append(system.prefix(3) + system.suffix(3)) }
        return secrets.map(\.trimmingZeros).filter { $0.count >= 4 }.flatMap { [$0, Data($0.reversed())] }
    }

    private static func hidden(_ value: Data) -> String { "hidden, \(value.count) bytes" }
}

private extension String {
    /// The names of some brands end with a part of the Bluetooth address, for example "LFTB01-P-1DEE".
    var number: Substring? { firstMatch(of: /[-_ ]([0-9A-Fa-f]{4,12})$/)?.output.1 }
    var withoutNumber: String { number.map { dropLast($0.count) + "…" } ?? self }
}

private extension Broadcast {
    /// The data of an Oral-B is its live data. Its charger, which sends more, and other brands, such as Oclean, send their Bluetooth
    /// address there.
    var hasHiddenData: Bool { !manufacturerData.starts(with: [0xDC, 0x00]) || manufacturerData.count > OralBBroadcast.length }

    /// Everything but the name and the time.
    var content: [AnyHashable] { [services, manufacturerData, serviceData] }
}

private extension Data {
    var trimmingZeros: Data { Data(drop { $0 == 0 }.reversed().drop { $0 == 0 }.reversed()) }
}

private extension Sequence {
    func uniqued(by key: (Element) -> some Hashable) -> [Element] {
        var seen: Set<AnyHashable> = []
        return filter { seen.insert(key($0)).inserted }
    }
}
