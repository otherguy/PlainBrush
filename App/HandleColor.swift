import CoreGraphics

/// The colours of the handles. The brush does not report its colour, so the user picks it.
enum HandleColor: String, CaseIterable, Codable {
    case purple, blue, pink, white

    /// The colours from the foot to the shoulder of the handle. The parts between them blend.
    var gradient: [(height: CGFloat, color: CGColor)] {
        switch self {
        case .purple: [(0, .hex(0x312D3A)), (0.2, .hex(0x352F41)), (0.62, .hex(0x5C3A7A)), (1, .hex(0x7B4797))]
        case .blue: [(0, .hex(0x1D3359)), (0.55, .hex(0x243F6E)), (1, .hex(0x25284A))]
        case .pink: [(0, .hex(0xE4C9CF)), (0.6, .hex(0xE6CDD3)), (0.85, .hex(0xF3EEF0)), (1, .hex(0xF6F5F5))]
        case .white: [(0, .hex(0xF1F1EF)), (1, .hex(0xF6F6F4))]
        }
    }

    /// The colour of the signs that shine through the handle.
    var light: CGColor {
        self == .blue ? .hex(0x7FD0F5) : .hex(0xFFFFFF)
    }

    /// The colour of the battery sign: yellow below 20 %, amber below 10 %.
    func batteryLight(level: Int?) -> CGColor {
        switch level ?? 100 {
        case ..<10: .hex(0xFF7A00)
        case ..<20: .hex(0xFFD60A)
        default: light
        }
    }
}

extension CGColor {
    static func hex(_ value: Int) -> CGColor {
        CGColor(
            srgbRed: CGFloat(value >> 16 & 0xFF) / 255, green: CGFloat(value >> 8 & 0xFF) / 255,
            blue: CGFloat(value & 0xFF) / 255, alpha: 1
        )
    }
}
