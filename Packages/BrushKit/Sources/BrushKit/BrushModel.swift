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
    public enum Family: String, Codable, Sendable, CaseIterable {
        case diamondClean9000, diamondCleanSmart, prestige, expertClean, other

        /// Confirmed means tested with BrushKit on a real handle. All others follow reports from other projects.
        public var isConfirmed: Bool { self == .diamondClean9000 }
    }

    public let family: Family
    /// The meaning of the mode number in `4080`, which counts through the modes of the model.
    let modes: [BrushingMode]
    /// Prestige handles report the selected mode as an ID in `4022`.
    let reportsModeAsRoutineID: Bool

    public static func numbered(_ modelNumber: String) -> BrushModel {
        let number = modelNumber.uppercased()
        let row = table.first { row in row.prefixes.contains { number.hasPrefix($0) } }
        return row?.model ?? BrushModel(family: .other, modes: allModes, reportsModeAsRoutineID: false)
    }

    public func mode(number: Int?, routineID: Int?) -> BrushingMode? {
        if reportsModeAsRoutineID, let routineID { return Self.modesByRoutineID[routineID] }
        guard let number, modes.indices.contains(number) else { return nil }
        return modes[number]
    }

    private static let allModes: [BrushingMode] = [
        .clean, .whitePlus, .gumHealth, .deepCleanPlus, .tongueCare, .sensitive
    ]
    private static let modesByRoutineID: [Int: BrushingMode] = [
        0: .clean, 1: .whitePlus, 2: .gumHealth, 3: .tongueCare, 4: .deepCleanPlus, 5: .sensitive
    ]

    /// Mode lists from philips_sonicare_ble (MIT). HX960X has no White+ mode, which fits ExpertClean.
    private static let table: [(prefixes: [String], model: BrushModel)] = [
        (["HX991"], BrushModel(
            family: .diamondClean9000, modes: [.clean, .whitePlus, .gumHealth, .deepCleanPlus], reportsModeAsRoutineID: false
        )),
        (["HX9996", "HX999"], BrushModel(family: .prestige, modes: allModes, reportsModeAsRoutineID: true)),
        (["HX990", "HX992", "HX993"], BrushModel(
            family: .diamondCleanSmart, modes: allModes, reportsModeAsRoutineID: false
        )),
        (["HX960"], BrushModel(
            family: .expertClean, modes: [.clean, .gumHealth, .deepCleanPlus], reportsModeAsRoutineID: false
        )),
        (["HX961"], BrushModel(
            family: .expertClean, modes: [.clean, .whitePlus, .deepCleanPlus], reportsModeAsRoutineID: false
        )),
        (["HX962", "HX969"], BrushModel(family: .expertClean, modes: allModes, reportsModeAsRoutineID: false)),
        (["HX9120"], BrushModel(
            family: .other, modes: [.clean, .whitePlus, .deepCleanPlus], reportsModeAsRoutineID: false
        ))
    ]
}
