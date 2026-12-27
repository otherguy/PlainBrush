import Foundation

public enum HeadKind: Int, Codable, Sendable {
    case clean = 0, white, gums, tongue, allInOne, sensitive, withoutChip
}

/// A brush head product, from the ring ID in its chip. `docs/PROTOCOL.md` names the sources of the list.
public struct HeadProduct: Equatable, Sendable {
    /// The raw value is the name of the product.
    public enum Series: String, Sendable {
        case premiumPlaqueControl = "Premium Plaque Control"
        case premiumGumCare = "Premium Gum Care"
        case premiumWhite = "Premium White"
        case optimalPlaqueControl = "Optimal Plaque Control"
        case optimalGumCare = "Optimal Gum Care"
        case optimalWhite = "Optimal White"
        case interCare = "InterCare"
        case tongueCare = "TongueCare+"
        case premiumAllInOne = "Premium All-in-One"
        case simplyClean = "SimplyClean"
        case proResults = "ProResults"
        case sensitive = "Sensitive"
        case gentleClean = "Gentle Clean"
    }

    public let series: Series
    public let isBlack: Bool
    public let isCompact: Bool

    init(_ series: Series, black: Bool = false, compact: Bool = false) {
        self.series = series
        isBlack = black
        isCompact = compact
    }

    public var name: String { series.rawValue }

    /// The letters on the neck of the head, or nil when they are not known.
    public var letters: String? {
        switch series {
        case .premiumPlaqueControl: "C3"
        case .premiumGumCare: "G3"
        case .premiumWhite: "W3"
        case .optimalPlaqueControl: "C2"
        case .optimalGumCare: "G2"
        case .optimalWhite: isCompact ? "Wc" : "W"
        case .interCare: "i"
        case .tongueCare: "T1"
        case .premiumAllInOne: "A3"
        case .simplyClean, .proResults: "C1"
        case .sensitive: "S2"
        case .gentleClean: nil
        }
    }

    static let byRingID: [Int: HeadProduct] = [
        1: .init(.premiumPlaqueControl), 2: .init(.premiumPlaqueControl, black: true),
        3: .init(.premiumGumCare), 4: .init(.premiumGumCare, black: true),
        5: .init(.premiumWhite), 6: .init(.premiumWhite, black: true),
        7: .init(.optimalPlaqueControl), 8: .init(.optimalGumCare),
        9: .init(.optimalWhite), 10: .init(.optimalWhite, black: true), 11: .init(.optimalWhite, compact: true),
        12: .init(.interCare), 13: .init(.interCare, compact: true),
        14: .init(.tongueCare), 15: .init(.tongueCare, black: true),
        16: .init(.premiumAllInOne), 17: .init(.premiumAllInOne, black: true),
        18: .init(.simplyClean), 19: .init(.proResults),
        20: .init(.sensitive), 21: .init(.sensitive, black: true),
        22: .init(.gentleClean)
    ]
}

/// A brush head, and how long it was used.
public struct BrushHead: Equatable, Sendable {
    /// A routine of the usual length, which the count of remaining sessions is based on.
    public static let sessionSeconds = 120
    /// The limit of all known heads. `docs/PROTOCOL.md` names the source.
    static let usualLimitSeconds = 21600

    /// Empty when the handle counts the use without a chip.
    public let chipID: Data
    public let kind: HeadKind?
    public let ringID: Int?
    public let useSeconds: Int
    public let limitSeconds: Int
    /// The days until the handle asks for a new head, also when the user does not brush. Only an Oral-B counts them.
    private let daysUntilReminder: Int?

    /// Returns nil for a chip ID of zeros, which the handle reports when it reads no chip.
    public init?(chipID: Data, kind: HeadKind?, ringID: Int?, useSeconds: Int, limitSeconds: Int) {
        guard !chipID.isEmpty, !chipID.isAllZero else { return nil }
        self.chipID = chipID
        self.kind = kind
        self.ringID = ringID
        self.useSeconds = useSeconds
        self.limitSeconds = limitSeconds
        daysUntilReminder = nil
    }

    /// Reads the reminder of an Oral-B, which knows no product. Returns nil when the user turned it off.
    init?(oralBReminder reminder: Data) {
        // 254 is a reminder in an interval, and nobody knows what its numbers mean.
        guard let state = reminder.first, state < 254, let days = reminder.littleEndian(1 ..< 3), days != 0xFFFF,
              let secondsLeft = reminder.littleEndian(3 ..< 5), secondsLeft != 0xFFFF else { return nil }
        chipID = Data()
        kind = nil
        ringID = nil
        // The app of the brand starts with the same six hours as a Sonicare.
        limitSeconds = max(Self.usualLimitSeconds, secondsLeft)
        useSeconds = limitSeconds - secondsLeft
        daysUntilReminder = days
    }

    public var product: HeadProduct? { ringID.flatMap { HeadProduct.byRingID[$0] } }
    /// True when the chip names a product that this version does not know.
    public var isUnknown: Bool { ringID != nil && product == nil }

    /// 0 for a new head, 1 for a head at its limit.
    public var wear: Double { limitSeconds > 0 ? min(1, Double(useSeconds) / Double(limitSeconds)) : 0 }

    public var sessionsLeft: Int { max(0, limitSeconds - useSeconds) / Self.sessionSeconds }
    public var isWornOutSoon: Bool { sessionsLeft <= 30 || (daysUntilReminder ?? .max) <= 14 }
    public var sessionLimit: Int { limitSeconds / Self.sessionSeconds }

    /// The sessions that wore this head, out of all sessions with the newest first. An Oral-B does not say which head it has, so
    /// these are as many of the newest ones as fit in the use of the head.
    public func sessions(outOf all: [StoredSession]) -> [StoredSession] {
        guard chipID.isEmpty else { return all.filter { $0.head?.chipID == chipID } }
        var rest = useSeconds
        return Array(all.prefix { session in
            rest -= session.duration
            return rest >= 0
        })
    }

    /// The time until the limit in days, weeks or months, or nil when too little is known to tell.
    public func timeLeft(after sessions: [StoredSession], now: Date = .now) -> DateComponents? {
        let ends = [daysLeft(after: sessions, now: now), daysUntilReminder.map(Double.init)].compactMap(\.self)
        guard sessionsLeft > 0, daysUntilReminder != 0, let days = ends.min() else { return nil }
        return switch days {
        case ..<14: DateComponents(day: max(1, Int(days.rounded())))
        case ..<60: DateComponents(weekOfMonth: Int((days / 7).rounded()))
        default: DateComponents(month: Int((days / 30.44).rounded()))
        }
    }

    /// The days until the limit when the use goes on as in the last 30 days, or nil until three days have passed.
    ///
    /// Too much pressure adds wear to the brushing time, so the count of the head gives the pace. A head that is new
    /// gets the brushing time of all sessions, because its count does not show a pace yet.
    func daysLeft(after sessions: [StoredSession], now: Date) -> Double? {
        let recent = sessions.compactMap { session in session.startedAt.map { (start: $0, session: session) } }
            .filter { $0.start <= now && $0.start > now.addingTimeInterval(-30 * 86400) }
            .sorted { $0.start < $1.start }
        func perDay(_ seconds: Int, since start: Date?) -> Double? {
            guard let start, seconds > 0 else { return nil }
            let days = now.timeIntervalSince(start) / 86400
            return days >= 3 ? Double(seconds) / days : nil
        }
        // The first session only starts the count, because its day began before it.
        let own = recent.first { $0.session.head?.chipID == chipID }
        let use = own?.session.head.map { useSeconds - $0.useSeconds } ?? 0
        let brushing = recent.dropFirst().reduce(0) { $0 + $1.session.duration }
        guard let pace = perDay(use, since: own?.start) ?? perDay(brushing, since: recent.first?.start) else { return nil }
        return Double(max(0, limitSeconds - useSeconds)) / pace
    }
}
