import BrushKit
import CoreGraphics

/// How a handle looks: its 3D shape and its colours.
struct HandleLook: Hashable {
    let family: BrushModel.Family
    let color: HandleColor

    /// Before the first connection the model is not known, so the handle looks like the one of the demo.
    init(_ reading: HandleReading, color: HandleColor) {
        family = reading.model?.family ?? .diamondClean9000
        self.color = color
    }

    var model: String {
        switch family {
        case .diamondClean9000: "handle-diamondclean-9000"
        case .diamondCleanSmart: "handle-diamondclean-smart"
        case .prestige: "handle-prestige"
        case .expertClean: "handle-expertclean"
        case .kids, .other: "handle-plain"
        }
    }

    /// The colours from the foot to the shoulder of the handle. The parts between them blend.
    var gradient: [(height: CGFloat, color: CGColor)] {
        switch (color, family) {
        case (.purple, _): [(0, .hex(0x312D3A)), (0.2, .hex(0x352F41)), (0.62, .hex(0x5C3A7A)), (1, .hex(0x7B4797))]
        case (.blue, .diamondCleanSmart): [(0, .hex(0x5E6284)), (1, .hex(0x6C7093))]
        case (.blue, .prestige): [(0, .hex(0x202C3D)), (1, .hex(0x2B394C))]
        case (.blue, _): [(0, .hex(0x1D3359)), (0.55, .hex(0x243F6E)), (1, .hex(0x25284A))]
        case (.pink, .diamondClean9000):
            [(0, .hex(0xE4C9CF)), (0.6, .hex(0xE6CDD3)), (0.85, .hex(0xF3EEF0)), (1, .hex(0xF6F5F5))]
        case (.pink, .prestige): [(0, .hex(0xD5AFA9)), (1, .hex(0xDDBBB4))]
        case (.pink, _): [(0, .hex(0xEFC3CB)), (1, .hex(0xF2CBD2))]
        case (.white, _): [(0, .hex(0xF1F1EF)), (1, .hex(0xF6F6F4))]
        case (.black, _): [(0, .hex(0x17181A)), (1, .hex(0x1E1F21))]
        case (.champagne, _): [(0, .hex(0xDCC7B2)), (1, .hex(0xE6D6C5))]
        }
    }

    private var isBright: Bool { [.pink, .white, .champagne].contains(color) }

    /// The colour of the signs that shine. On a bright handle they are dark, so that they stand out.
    var light: CGColor {
        if isBright { return .hex(0x0A1218) }
        return color == .blue && family == .diamondClean9000 ? .hex(0x7FD0F5) : .hex(0xFFFFFF)
    }

    /// The colour of the names of the other modes, and of the steps above the intensity.
    var unlitSign: CGColor {
        if family == .expertClean, isBright { return .hex(0xF7F8F9) }
        return isBright ? .hex(0x6C6A73) : .hex(color == .black ? 0x5E6063 : 0x9A97A3)
    }

    /// The colour of the panel around the buttons of an ExpertClean.
    var panel: CGColor { .hex(isBright ? 0xB4BAC1 : 0x2A2C2F) }

    /// The colour of the battery sign: yellow below 20 %, amber below 10 %.
    func batteryLight(level: Int?) -> CGColor {
        switch level ?? 100 {
        case ..<10: .hex(0xFF7A00)
        case ..<20: .hex(0xFFD60A)
        default: light
        }
    }
}
