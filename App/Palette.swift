import SwiftUI

extension ShapeStyle where Self == LinearGradient {
    /// Pastel sky blue that turns into turquoise.
    static var page: LinearGradient {
        LinearGradient(colors: [Color(cgColor: .hex(0xC6EAF7)), Color(cgColor: .hex(0xD6F5EE))], startPoint: .top, endPoint: .bottom)
    }
}

/// Text has a contrast of at least 4.5 on the page, and each bristle has one of about 3.
extension ShapeStyle where Self == Color {
    static var ink: Color { Color(cgColor: .hex(0x16262C)) }
    static var secondaryInk: Color { Color(cgColor: .hex(0x44575F)) }
    static var fresh: Color { Color(cgColor: .hex(0x00786F)) }
    static var warning: Color { Color(cgColor: .hex(0xA3410F)) }
    static var pressure: Color { Color(cgColor: .hex(0xC96A00)) }
    static var used: Color { Color(cgColor: .hex(0x6F8A93)) }
}
