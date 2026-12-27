import Foundation

/// A handle with a brush head and sessions that exist only in the app, for people without a brush and for previews.
public struct DemoBrush: Sendable {
    /// The length of a brushing in White+, the mode of the demo.
    public static let brushingSeconds = 160
    public let reading: HandleReading
    /// The newest session first, one in the evening and one in the morning of each day.
    public let sessions: [StoredSession]

    /// Without a ring ID, no head is attached. With a number of elapsed seconds, a brushing is in progress until
    /// `brushingSeconds`, and then it is complete.
    public init(
        ringID: Int? = 10, battery: Int = 82, sessionCount: Int = 26, elapsed: Int? = nil, hasTooMuchPressure: Bool = false,
        now: Date = .now
    ) {
        let chip = Data([4, 1, 2, 3, 4, 5, 6])
        let durations = [120, 118, 180, 121, 64, 120, 176, 95, 120, 133, 180, 120, 31]
        let midnight = Calendar.current.startOfDay(for: now)
        // Minutes after midnight, for an evening and the morning before it.
        let times = [1327, 421, 1352, 433, 1318, 409, 1361, 428, 1340, 416]
        let starts = Array((0...).lazy.map { index in
            midnight.addingTimeInterval(Double(times[index % times.count] * 60 - index / 2 * 86400))
        }.filter { $0 < now.addingTimeInterval(-600) }.prefix(sessionCount))
        var use = 0
        sessions = starts.indices.reversed().map { index in
            let duration = durations[index % durations.count]
            use += duration
            return StoredSession(
                number: sessionCount - index, startedAt: starts[index], duration: duration, modeNumber: index % 3 == 0 ? 1 : 0,
                pressureSeconds: index % 5 == 2 ? Double(2 + index % 7) : 0,
                head: .init(chipID: chip, kind: .white, ringID: ringID ?? 10, useSeconds: use)
            )
        }.reversed()
        var reading = HandleReading()
        for (id, value) in [
            (.modelNumber, Data("HX991X".utf8)), (.firmware, Data("1.7.3".utf8)), (.battery, Data([UInt8(battery)])), (.mode, Data([1])),
            (.intensity, Data([2])), (.headChip, ringID == nil ? Data(count: 7) : chip), (.headKind, Data([1])),
            (.headRing, .littleEndian(ringID ?? 0, bytes: 2)), (.headLimit, .littleEndian(BrushHead.usualLimitSeconds, bytes: 2)),
            (.headUse, .littleEndian(use, bytes: 2))
        ] as [(CharacteristicID, Data)] {
            reading.apply(value, from: id)
        }
        if let elapsed, elapsed >= Self.brushingSeconds {
            reading.apply(Data([UInt8(RoutineState.complete.rawValue)]), from: .routineState)
        } else if let elapsed {
            reading.state = .running
            reading.elapsed = elapsed
            reading.target = Self.brushingSeconds
            reading.pressure = Pressure(value: 0, isTooHigh: hasTooMuchPressure)
        }
        self.reading = reading
    }
}
