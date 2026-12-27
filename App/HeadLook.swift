import BrushKit

/// How a brush head looks: its 3D shape, the letters on its neck and its colours.
struct HeadLook: Hashable {
    /// The colours of the tufts, in the order of the parts `tufts1`, `tufts2` and so on in the model.
    let tufts: [Int]
    /// The colour of the soft plate, or nil for a plate with the colour of the neck.
    let plate: Int?
    let model: String
    let letters: String
    let isBlack: Bool

    /// The head that comes with an iO handle of this colour, because an Oral-B does not say which head it has.
    init(withOralB color: HandleColor) {
        isBlack = [.black, .blue, .aqua].contains(color)
        (letters, plate, model) = ("", nil, "head-io")
        tufts = isBlack ? [0x2F78C4, 0xEAF1F8, 0x5E9FDD, 0xF4F7FA] : [0x4FA3D6, 0xF1F6F9, 0x35B4CB, 0xF4F7FA]
    }

    init(_ head: BrushHead) {
        let product = head.product
        letters = head.isUnknown ? "?" : product?.letters ?? ""
        isBlack = product?.isBlack ?? false
        let small = product?.isCompact == true ? "-compact" : ""
        (model, plate, tufts) = switch product?.series {
        case .premiumPlaqueControl: ("head-premium", 0x4E8FC7, [0xA9D03A, 0x3E8FDB, 0xABD0F7, 0xFFFFFF])
        case .premiumWhite: ("head-premium", 0xA4D65A, [0xFFFFFF, 0x4B97DD, 0xFFFFFF, 0x82AC34])
        case .premiumGumCare: ("head-gum", 0x7765B5, [0x9AC8F5, 0x3F8FDD, 0xABD0F7, 0xFFFFFF])
        case .optimalPlaqueControl: ("head-optimal", nil, [0x35B5A9, 0x2F86B5, 0x35B5A9, 0xFFFFFF, 0x35B5A9])
        case .optimalGumCare: ("head-optimal", nil, [0x5AB0E6, 0x2A7CC4, 0x62B5EA, 0xFFFFFF, 0xFFFFFF])
        case .optimalWhite: ("head-diamond\(small)", nil, [0xFFFFFF, 0x5B9BDD, 0x9CCB5B])
        case .interCare: ("head-inter\(small)", nil, [0x3F8EDB, 0xC0DC4A, 0x2FAE84, 0xFFFFFF])
        case .tongueCare: ("head-tongue", 0x3F8FE0, [0x5AA6F0])
        case .premiumAllInOne:
            ("head-all-in-one", isBlack ? 0x6F7275 : 0xC9CDD1, [0xF5A548, 0xF2BE85, 0xE9CBAA, 0x2F63D6, 0xEEE7DF, 0xF7F8FA])
        case .simplyClean: ("head-round", nil, [0x4F95DC, 0x4F95DC, 0x6CCBA9, 0xFFFFFF])
        case .proResults: ("head-round", nil, [0x5CC7A0, 0x2F62C8, 0x5CC7A0, 0x5CC7A0])
        case .sensitive: ("head-sensitive", nil, [0x8C97E6, 0xFFFFFF, 0x9270D6, 0x3F86D6])
        case .gentleClean, nil: ("head-round", nil, [0xF0F2F3, 0xF0F2F3, 0xF0F2F3, 0xF0F2F3])
        }
    }
}
