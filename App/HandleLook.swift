import BrushKit
import CoreGraphics

/// How a handle looks: its 3D shape and its colours.
struct HandleLook: Hashable {
    let family: BrushModel.Family
    let color: HandleColor
    /// The panel of an ExpertClean has the names of its modes, and the 7300 has no White+.
    private let hasWhitePlus: Bool

    init(_ reading: HandleReading, color: HandleColor) {
        family = reading.model?.family ?? Self.family(of: color)
        hasWhitePlus = reading.model?.modes.contains(.whitePlus) ?? true
        self.color = color
    }

    /// Before the first connection the model is not known. Only one family has some of the colours, and the others are on the handle
    /// of the demo.
    private static func family(of color: HandleColor) -> BrushModel.Family {
        switch color {
        case .aqua, .green: .kids
        case .whiteGold: .expertClean
        default: .diamondClean9000
        }
    }

    var model: String {
        switch family {
        case .diamondClean9000: "handle-diamondclean-9000"
        case .diamondCleanSmart: "handle-diamondclean-smart"
        case .prestige: "handle-prestige"
        case .expertClean: hasWhitePlus ? "handle-expertclean" : "handle-expertclean-7300"
        case .kids: "handle-kids"
        case .other: "handle-plain"
        }
    }

    /// The colours from the foot to the shoulder of the handle. The parts between them blend.
    var gradient: [(height: CGFloat, color: CGColor)] {
        switch (color, family) {
        case (.purple, .kids): [(0, .hex(0x9D9BD2)), (1, .hex(0xA5A3D8))]
        case (.purple, _): [(0, .hex(0x312D3A)), (0.2, .hex(0x352F41)), (0.62, .hex(0x5C3A7A)), (1, .hex(0x7B4797))]
        case (.blue, .diamondCleanSmart): [(0, .hex(0x5E6284)), (1, .hex(0x6C7093))]
        case (.blue, .prestige): [(0, .hex(0x202C3D)), (1, .hex(0x2B394C))]
        case (.blue, _): [(0, .hex(0x1D3359)), (0.55, .hex(0x243F6E)), (1, .hex(0x25284A))]
        case (.pink, .diamondClean9000):
            [(0, .hex(0xE4C9CF)), (0.6, .hex(0xE6CDD3)), (0.85, .hex(0xF3EEF0)), (1, .hex(0xF6F5F5))]
        case (.pink, .kids): [(0, .hex(0xEE93AA)), (1, .hex(0xF09BB1))]
        case (.pink, .prestige): [(0, .hex(0xD5AFA9)), (1, .hex(0xDDBBB4))]
        case (.pink, _): [(0, .hex(0xEFC3CB)), (1, .hex(0xF2CBD2))]
        case (.white, _), (.whiteGold, _): [(0, .hex(0xF1F1EF)), (1, .hex(0xF6F6F4))]
        case (.black, _): [(0, .hex(0x17181A)), (1, .hex(0x1E1F21))]
        case (.champagne, _): [(0, .hex(0xDCC7B2)), (1, .hex(0xE6D6C5))]
        case (.aqua, _): [(0, .hex(0x45B3C6)), (1, .hex(0x4FB9CB))]
        case (.green, _): [(0, .hex(0x92BE4C)), (1, .hex(0x9BC655))]
        }
    }

    /// The colours of the button that picks this handle, from the bottom to the top.
    var swatch: [CGColor] {
        let body = gradient.map(\.color)
        // Half gold, because the body is as white as the one of a white handle.
        return color == .whiteGold ? [panel, panel] + body : body
    }

    private var isBright: Bool { [.pink, .white, .champagne, .whiteGold].contains(color) }

    /// The colour of the signs that shine. On a bright handle they are dark, so that they stand out. A handle for kids has green
    /// lights.
    var light: CGColor {
        if family == .kids { return .hex(0xB4F02A) }
        if isBright { return .hex(0x0A1218) }
        return color == .blue && family == .diamondClean9000 ? .hex(0x7FD0F5) : .hex(0xFFFFFF)
    }

    /// The colour of the names of the other modes, and of the steps above the intensity.
    var unlitSign: CGColor {
        if family == .expertClean, isBright { return .hex(0xF7F8F9) }
        return isBright ? .hex(0x6C6A73) : .hex(color == .black ? 0x5E6063 : 0x9A97A3)
    }

    /// The colour of the panel around the buttons of an ExpertClean, and of the white front of a handle for kids.
    var panel: CGColor {
        switch (color, family) {
        case (_, .kids): .hex(0xF4F5F5)
        case (.pink, _): .hex(0xD9BCC8)
        case (.whiteGold, _): .hex(0xCDBCAE)
        default: .hex(isBright ? 0xB4BAC1 : 0x2A2C2F)
        }
    }

    /// Nil for buttons with the colour of the body.
    var buttons: CGColor? { color == .whiteGold && family == .expertClean ? .hex(0xDACBBF) : nil }

    /// The colour of the battery sign: yellow below 20 %, amber below 10 %.
    func batteryLight(level: Int?) -> CGColor {
        switch level ?? 100 {
        case ..<10: .hex(0xFF7A00)
        case ..<20: .hex(0xFFD60A)
        default: light
        }
    }
}
