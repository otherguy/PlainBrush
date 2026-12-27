import Foundation

/// The brands differ in how they send their values.
public enum HandleBrand: Sendable { case sonicare, oralB }

public enum BrushingMode: String, Codable, Sendable, CaseIterable {
    case clean, whitePlus, gumHealth, deepCleanPlus, tongueCare, sensitive
    /// The modes of an Oral-B, which also has a Sensitive.
    case dailyClean, gumCare, whitening, intense, superSensitive, tongueClean, smartAdapt, gentleWhite

    /// How many equal parts the handle signals. White+ and Gum Health come back to some teeth. An Oral-B sends its own number.
    public var segmentCount: Int {
        switch self {
        case .clean, .deepCleanPlus, .sensitive: 6
        case .whitePlus: 8
        case .gumHealth: 10
        case .tongueCare: 1
        case .dailyClean, .gumCare, .whitening, .intense, .superSensitive, .tongueClean, .smartAdapt, .gentleWhite: 4
        }
    }
}

/// What the app knows about a handle, looked up by the model number that the handle reports.
public struct BrushModel: Equatable, Sendable {
    public enum Family: String, Codable, Sendable {
        case diamondClean9000, diamondCleanSmart, prestige, expertClean, kids, other
        /// `otherIO` is each other series of the iO, or one that is not known yet.
        case io9, io10, otherIO

        /// Nil for a model that the app does not know.
        public var name: String? {
            switch self {
            case .diamondClean9000: "DiamondClean 9000"
            case .diamondCleanSmart: "DiamondClean Smart"
            case .prestige: "Prestige 9900"
            case .expertClean: "ExpertClean"
            case .kids: "Sonicare for Kids"
            case .io9: "iO Series 9"
            case .io10: "iO Series 10"
            case .otherIO: "iO"
            case .other: nil
            }
        }

        public var brand: HandleBrand {
            switch self {
            case .io9, .io10, .otherIO: .oralB
            case .diamondClean9000, .diamondCleanSmart, .prestige, .expertClean, .kids, .other: .sonicare
            }
        }
    }

    public let family: Family
    /// The meaning of the mode number in `4080`, which counts through the modes of the model.
    public let modes: [BrushingMode]
    /// Nil when the number of parts depends on the mode.
    var segmentCount: Int? { family == .kids || brand == .oralB ? 4 : nil }
    public var brand: HandleBrand { family.brand }
    /// Prestige handles report the selected mode as an ID in `4022`. Their number in `4080` is always 0.
    var reportsModeAsRoutineID: Bool { family == .prestige }

    public static func numbered(_ modelNumber: String) -> BrushModel {
        let number = modelNumber.uppercased()
        let row = table.first { row in row.prefixes.contains { number.hasPrefix($0) } }
        return row?.model ?? BrushModel(family: .other, modes: allModes)
    }

    public func mode(number: Int?, routineID: Int?) -> BrushingMode? {
        if brand == .oralB { return number.flatMap { Self.modesByOralBNumber[$0] } }
        if reportsModeAsRoutineID { return routineID.flatMap { Self.modesByRoutineID[$0] } }
        guard let number, modes.indices.contains(number) else { return nil }
        return modes[number]
    }

    /// The official app uses this order for each model that has no other list.
    private static let allModes: [BrushingMode] = [
        .clean, .whitePlus, .gumHealth, .deepCleanPlus, .tongueCare, .sensitive
    ]
    private static let modesByRoutineID: [Int: BrushingMode] = [
        0: .clean, 1: .whitePlus, 2: .gumHealth, 3: .tongueCare, 4: .deepCleanPlus, 5: .sensitive
    ]

    /// The numbers from oralb-ble (MIT), which are the same for each iO. The handle does not say which modes its series has.
    private static let modesByOralBNumber: [Int: BrushingMode] = [
        0: .dailyClean, 1: .sensitive, 2: .gumCare, 3: .whitening, 4: .intense, 5: .superSensitive, 6: .tongueClean,
        11: .smartAdapt, 12: .gentleWhite
    ]

    /// Mode lists from philips_sonicare_ble (MIT). HX960X has no White+ mode, which fits ExpertClean.
    /// The first row that fits counts.
    private static let table: [(prefixes: [String], model: BrushModel)] = [
        (["HX991"], BrushModel(family: .diamondClean9000, modes: [.clean, .whitePlus, .gumHealth, .deepCleanPlus])),
        (["HX999"], BrushModel(family: .prestige, modes: allModes)),
        (["HX99"], BrushModel(family: .diamondCleanSmart, modes: allModes)),
        (["HX960"], BrushModel(family: .expertClean, modes: [.clean, .gumHealth, .deepCleanPlus])),
        (["HX961"], BrushModel(family: .expertClean, modes: [.clean, .whitePlus, .deepCleanPlus])),
        (["HX962", "HX969", "HX97"], BrushModel(family: .expertClean, modes: allModes)),
        (["HX9120"], BrushModel(family: .other, modes: [.clean, .whitePlus, .deepCleanPlus])),
        // Philips gives these handles two modes, but their values are not known.
        (["HX63"], BrushModel(family: .kids, modes: [])),
        // The modes of an Oral-B are in `modesByOralBNumber`.
        (["IO 9"], BrushModel(family: .io9, modes: [])),
        (["IO 10"], BrushModel(family: .io10, modes: [])),
        (["IO"], BrushModel(family: .otherIO, modes: []))
    ]
}
