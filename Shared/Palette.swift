import SwiftUI

extension ShapeStyle where Self == LinearGradient {
    /// Pastel sky blue that turns into mint. The watch has a black page, as its system apps do.
    static var page: LinearGradient {
        LinearGradient(
            colors: [.on(light: 0xB0DFFA, black: 0), .on(light: 0xCDF7DE, black: 0)], startPoint: .top, endPoint: .bottom
        )
    }
}

/// Text has a contrast of at least 4.5 on the page, and each bristle has one of about 3.
extension ShapeStyle where Self == Color {
    static var ink: Color { .on(light: 0x16262C, black: 0xF2F8F9) }
    static var secondaryInk: Color { .on(light: 0x44575F, black: 0xA9BDC4) }
    static var fresh: Color { .on(light: 0x00675F, black: 0x4FD8CB) }
    static var warning: Color { .on(light: 0x9A3C0C, black: 0xFFB27A) }
    /// For a button that deletes data. The red of the system has a contrast of only 3.6 on white.
    static var destructive: Color { .on(light: 0xC8102E, black: 0xFF6B6B) }
    static var pressure: Color { .on(light: 0xBC6100, black: 0xFF8A1F) }
    static var used: Color { .on(light: 0x627D86, black: 0x8FA6AE) }
    /// A day with all brushings. A white symbol on it has a contrast of 4.4.
    static var complete: Color { .on(light: 0x178A42, black: 0x4FD87A) }
}

private extension Color {
    /// The color for the light page of the phone, or for the black page of the watch.
    static func on(light: Int, black: Int) -> Color {
        #if os(watchOS)
        Color(cgColor: .hex(black))
        #else
        Color(cgColor: .hex(light))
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
