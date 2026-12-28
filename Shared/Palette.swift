import SwiftUI

extension ShapeStyle where Self == LinearGradient {
    /// Pastel sky blue that turns into mint, and in Dark Mode a night sky that turns into deep water. The watch has a black page, as
    /// its system apps do.
    static var page: LinearGradient {
        #if os(watchOS)
        let colors = [Color.black]
        #else
        let colors = [Color.on(light: 0xB0DFFA, dark: 0x0A1B2E), .on(light: 0xCDF7DE, dark: 0x06332F)]
        #endif
        return LinearGradient(colors: colors, startPoint: .top, endPoint: .bottom)
    }
}

/// Text has a contrast of at least 4.5 on the page, and each bristle has one of about 3.
extension ShapeStyle where Self == Color {
    static var ink: Color { .on(light: 0x16262C, dark: 0xF2F8F9) }
    static var secondaryInk: Color { .on(light: 0x44575F, dark: 0xA9BDC4) }
    static var fresh: Color { .on(light: 0x00675F, dark: 0x4FD8CB) }
    /// Fresh behind white text.
    static var freshFill: Color { .on(light: 0x00675F, dark: 0x008479) }
    static var warning: Color { .on(light: 0x9A3C0C, dark: 0xFFB27A) }
    /// For a button that deletes data. The red of the system has a contrast of only 3.6 on white.
    static var destructive: Color { .on(light: 0xC8102E, dark: 0xFF6B6B) }
    /// Destructive behind white text.
    static var destructiveFill: Color { Color(cgColor: .hex(0xC8102E)) }
    static var pressure: Color { .on(light: 0xBC6100, dark: 0xFF8A1F) }
    static var used: Color { .on(light: 0x627D86, dark: 0x8FA6AE) }
    /// A day with all brushings.
    static var complete: Color { .on(light: 0x178A42, dark: 0x4FD87A) }
    /// A sign or a text on `fresh`, `complete` or `pressure`. Its contrast is at least 4, and 6 on `fresh`.
    static var onMark: Color { .on(light: 0xFFFFFF, dark: 0x042938) }
    /// The area of the content below the brush. The page shines through it.
    static var card: Color { .on(light: .white.opacity(0.65), dark: .white.opacity(0.09)) }
}

private extension Color {
    static func on(light: Int, dark: Int) -> Color { on(light: Color(cgColor: .hex(light)), dark: Color(cgColor: .hex(dark))) }

    /// The color for the light or the dark page of the phone. The page of the watch is always dark.
    static func on(light: Color, dark: Color) -> Color {
        #if os(watchOS)
        dark
        #else
        Color(uiColor: UIColor { UIColor($0.userInterfaceStyle == .dark ? dark : light) })
        #endif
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
