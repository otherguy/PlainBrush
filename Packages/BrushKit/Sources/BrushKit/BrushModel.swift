import Foundation

public enum BrushingMode: String, Codable, Sendable, CaseIterable {
    case clean, whitePlus, gumHealth, deepCleanPlus, tongueCare, sensitive

    /// How many equal parts the handle signals. White+ and Gum Health come back to some teeth.
    public var segmentCount: Int {
        switch self {
        case .clean, .deepCleanPlus, .sensitive: 6
        case .whitePlus: 8
        case .gumHealth: 10
        case .tongueCare: 1
        }
    }
}

/// What the app knows about a handle, looked up by the model number that the handle reports.
public struct BrushModel: Equatable, Sendable {
    public enum Family: String, Codable, Sendable {
        case diamondClean9000, diamondCleanSmart, prestige, expertClean, kids, other

        /// Nil for a model that the app does not know.
        public var name: String? {
            switch self {
            case .diamondClean9000: "DiamondClean 9000"
            case .diamondCleanSmart: "DiamondClean Smart"
            case .prestige: "Prestige 9900"
            case .expertClean: "ExpertClean"
            case .kids: "Sonicare for Kids"
            case .other: nil
            }
        }
    }

    public let family: Family
    /// The meaning of the mode number in `4080`, which counts through the modes of the model.
    public let modes: [BrushingMode]
    /// Nil when the number of parts depends on the mode.
    var segmentCount: Int? { family == .kids ? 4 : nil }
    /// Prestige handles report the selected mode as an ID in `4022`. Their number in `4080` is always 0.
    var reportsModeAsRoutineID: Bool { family == .prestige }

    public static func numbered(_ modelNumber: String) -> BrushModel {
        let number = modelNumber.uppercased()
        let row = table.first { row in row.prefixes.contains { number.hasPrefix($0) } }
        return row?.model ?? BrushModel(family: .other, modes: allModes)
    }

    public func mode(number: Int?, routineID: Int?) -> BrushingMode? {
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
        (["HX63"], BrushModel(family: .kids, modes: []))
    ]
}
