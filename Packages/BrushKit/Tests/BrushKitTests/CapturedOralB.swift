@testable import BrushKit
import Foundation

/// Broadcasts of real Oral-B iO handles with protocol 8, without the two bytes of the company. The recordings are test data of
/// toothbrush-card (MIT License), see `NOTICES.md`.
enum CapturedOralB {
    /// An iO 6 in Intense: on at 0 s, paused at 11 s, on again, and off for good at 51 s. Then it shows its result.
    static let endedEarly = """
    0836520832000004000400 083652033a000004010404 0836520332000504010404 0836520332000904010404 0836520332000b04010404
    083652093a000b04010404 0836520932000b04010404 0836520332000b04010404 0836520332000c04010404 0836520332001d04010404
    0836520332001e04020404 0836520332003104020404 0836520332003204020404 0836520a32003304020404 0836520a36003304020404
    """.frames

    /// Daily Clean until 165 s, with too much pressure at 123 s. The timer jumps from 89 s to 116 s.
    static let complete = """
    0836520332000100010404 0836520332001d00010404 0836520332001e00020404 0836520332003b00020404 0836520332010000030404
    0836520332011d00030404 0836520332013800070404 0836520332013b00070404 0836520332020000070404 0836520332020300070404
    08365203f2020300070404 0836520332020300070404 0836520332022400070404 0836520a32022d00070404
    """.frames

    /// An iO 9 that shows its menu of modes.
    static let iO9 = "0836520832000005000100"
    static let idle = "0836520232000000000100"
    static let brushing = "0836520332000100010104"

    /// The last session of a handle, with another number and another start: 130 s of 120 s in Sensitive, battery 36 %.
    static func session(number: Int = 12, start: Int = 800_000_000, seconds: Int = 130, tooHigh: Int = 0) -> Data {
        let parts: [Data] = [
            .littleEndian(start, bytes: 4), .littleEndian(number, bytes: 2), Data(hex: "7880"), .littleEndian(seconds, bytes: 2),
            .littleEndian(tooHigh, bytes: 2), Data(hex: "1e0505060001010124")
        ]
        return Data(parts.joined())
    }
}

private extension String {
    var frames: [String] { split(whereSeparator: \.isWhitespace).map(String.init) }
}

extension Broadcast {
    /// A broadcast of Procter & Gamble.
    init(oralB hex: String) { self.init(name: "Oral-B Toothbrush", manufacturerData: Data(hex: "dc00" + hex)) }
}
