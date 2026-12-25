import SwiftUI

extension ShapeStyle where Self == LinearGradient {
    /// Pastel sky blue that turns into turquoise. The watch has a black page, as its system apps do.
    static var page: LinearGradient {
        LinearGradient(
            colors: [.on(light: 0xC6EAF7, black: 0), .on(light: 0xD6F5EE, black: 0)], startPoint: .top, endPoint: .bottom
        )
    }
}

/// Text has a contrast of at least 4.5 on the page, and each bristle has one of about 3.
extension ShapeStyle where Self == Color {
    static var ink: Color { .on(light: 0x16262C, black: 0xF2F8F9) }
    static var secondaryInk: Color { .on(light: 0x44575F, black: 0xA9BDC4) }
    static var fresh: Color { .on(light: 0x007269, black: 0x4FD8CB) }
    static var warning: Color { .on(light: 0xA3410F, black: 0xFFB27A) }
    static var pressure: Color { .on(light: 0xC96A00, black: 0xFF8A1F) }
    static var used: Color { .on(light: 0x6F8A93, black: 0x8FA6AE) }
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
