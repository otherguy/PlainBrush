import Foundation

/// A handle with a brush head and sessions that exist only in the app, for people without a brush and for previews.
public struct DemoBrush: Sendable {
    public let reading: HandleReading
    /// The newest session first, two on each day.
    public let sessions: [StoredSession]

    /// Without a ring ID, no head is attached. With a number of elapsed seconds, a brushing of two minutes is in progress.
    public init(
        ringID: Int? = 10, battery: Int = 82, sessionCount: Int = 26, elapsed: Int? = nil, hasTooMuchPressure: Bool = false,
        now: Date = .now
    ) {
        let chip = Data([4, 1, 2, 3, 4, 5, 6])
        let durations = [120, 118, 180, 121, 64, 120, 176, 95, 120, 133, 180, 120, 31]
        var use = 0
        sessions = (0 ..< sessionCount).reversed().map { index in
            let duration = durations[index % durations.count]
            use += duration
            return StoredSession(
                number: sessionCount - index, startedAt: now.addingTimeInterval(-Double(index) * 43200 - 3600),
                duration: duration, pressureSeconds: index % 5 == 2 ? 4 : 0,
                head: .init(chipID: chip, kind: .white, ringID: ringID ?? 10, useSeconds: use)
            )
        }.reversed()
        var reading = HandleReading()
        for (id, value) in [
            (.modelNumber, Data("HX991X".utf8)), (.firmware, Data("1.7.3".utf8)), (.battery, Data([UInt8(battery)])), (.mode, Data([1])),
            (.intensity, Data([2])), (.headChip, ringID == nil ? Data(count: 7) : chip), (.headKind, Data([1])),
            (.headRing, .littleEndian(ringID ?? 0, bytes: 2)), (.headLimit, .littleEndian(21600, bytes: 2)),
            (.headUse, .littleEndian(use, bytes: 2))
        ] as [(CharacteristicID, Data)] {
            reading.apply(value, from: id)
        }
        if let elapsed {
            reading.state = .running
            reading.elapsed = elapsed
            reading.target = 120
            reading.pressure = Pressure(value: 0, isTooHigh: hasTooMuchPressure)
        }
        self.reading = reading
    }
}
