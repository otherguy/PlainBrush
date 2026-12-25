import Foundation

public extension Data {
    var hex: String { map { String(format: "%02x", $0) }.joined() }

    /// The unsigned number in the given bytes, or nil when the data is shorter.
    func littleEndian(_ range: Range<Int>) -> Int? {
        guard count >= range.upperBound else { return nil }
        return range.reversed().reduce(0) { $0 << 8 | Int(self[startIndex + $1]) }
    }

    func signed16(at offset: Int) -> Int? {
        littleEndian(offset ..< offset + 2).map { Int(Int16(truncatingIfNeeded: $0)) }
    }

    static func littleEndian(_ value: Int, bytes: Int) -> Data {
        Data((0 ..< bytes).map { UInt8(truncatingIfNeeded: value >> (8 * $0)) })
    }

    /// The whole value as an unsigned number, for values of one to four bytes.
    internal var number: Int? { (1 ... 4).contains(count) ? littleEndian(0 ..< count) : nil }

    internal var text: String { (String(bytes: self, encoding: .utf8) ?? "").trimmingCharacters(in: .controlCharacters) }

    internal var isAllZero: Bool { allSatisfy { $0 == 0 } }
}
