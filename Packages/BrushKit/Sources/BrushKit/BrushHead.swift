import Foundation

public enum HeadKind: Int, Codable, Sendable {
    case clean = 0, white, gums, tongue, allInOne, sensitive, withoutChip
}

/// The brush head product, from the ring ID in its chip. The names come from python-sonicare (MIT).
public struct HeadProduct: Equatable, Sendable {
    public let name: String
    public let isBlack: Bool
    public let isCompact: Bool

    init(_ name: String, black: Bool = false, compact: Bool = false) {
        self.name = name
        isBlack = black
        isCompact = compact
    }

    static let byRingID: [Int: HeadProduct] = [
        1: .init("Premium Plaque Control"), 2: .init("Premium Plaque Control", black: true),
        3: .init("Premium Gum Care"), 4: .init("Premium Gum Care", black: true),
        5: .init("Premium White"), 6: .init("Premium White", black: true),
        7: .init("Optimal Plaque Control"), 8: .init("Optimal Gum Care"),
        9: .init("Optimal White"), 10: .init("Optimal White", black: true),
        11: .init("Optimal White", compact: true),
        12: .init("InterCare"), 13: .init("InterCare", compact: true),
        14: .init("TongueCare"), 15: .init("TongueCare", black: true)
    ]
}

/// A brush head with a chip, and how long it was used.
public struct BrushHead: Equatable, Sendable {
    /// A routine of the usual length, which the count of remaining sessions is based on.
    public static let sessionSeconds = 120

    public let chipID: Data
    public let kind: HeadKind?
    public let ringID: Int?
    public let useSeconds: Int
    public let limitSeconds: Int

    /// Returns nil for a chip ID of zeros, which the handle reports when it reads no chip.
    public init?(chipID: Data, kind: HeadKind?, ringID: Int?, useSeconds: Int, limitSeconds: Int) {
        guard !chipID.isEmpty, !chipID.isAllZero else { return nil }
        self.chipID = chipID
        self.kind = kind
        self.ringID = ringID
        self.useSeconds = useSeconds
        self.limitSeconds = limitSeconds
    }

    public var product: HeadProduct? { ringID.flatMap { HeadProduct.byRingID[$0] } }

    /// 0 for a new head, 1 for a head at its limit.
    public var wear: Double { limitSeconds > 0 ? min(1, Double(useSeconds) / Double(limitSeconds)) : 0 }

    public var sessionsLeft: Int { max(0, limitSeconds - useSeconds) / Self.sessionSeconds }
    public var sessionLimit: Int { limitSeconds / Self.sessionSeconds }
}
