@testable import BrushKit
import Foundation

extension Data {
    init(hex: String) {
        self.init(stride(from: 0, to: hex.count, by: 2).map { offset in
            let start = hex.index(hex.startIndex, offsetBy: offset)
            return UInt8(hex[start ..< hex.index(start, offsetBy: 2)], radix: 16)!
        })
    }
}

/// Transfers from an HX991X with firmware 1.7.3. The chip ID in the head records is replaced.
enum Captured {
    /// 61 s of Clean on high intensity, ended early.
    static let routine = RecordTransfer(
        header: Data(hex: "07000c000000796d"), pieces: [Data(hex: "00d713ab0107003d0078000002")], status: 0
    )
    /// 0.20 s with too much pressure in the same session.
    static let pressure = RecordTransfer(
        header: Data(hex: "070009000000d6a0"), pieces: [Data(hex: "00001400a0005a170e18")], status: 0
    )
    static let whitePlus = Data(hex: "c191aa0105008c00a0000102")
    static let deepClean = Data(hex: "ac91aa0104000d00b4000302")
    static let headRecord = Data(hex: "0104aabbccddeeffc0050a0000000000")
    static let recordWithoutHead = Data(hex: "00000000000000000000000000000000")
}

extension HandleReading {
    static func diamondClean9000(_ values: [CharacteristicID: String] = [:]) -> HandleReading { model("HX991X", values) }

    static func model(_ number: String, _ values: [CharacteristicID: String] = [:]) -> HandleReading {
        reading(values.merging([.modelNumber: Data(number.utf8).hex]) { given, _ in given })
    }

    static func reading(_ values: [CharacteristicID: String]) -> HandleReading {
        var reading = HandleReading()
        // The monitor reads the chip first as well, because a new chip clears the other values of the head.
        for (id, hex) in values.sorted(by: { first, _ in first.key == .headChip }) { reading.apply(Data(hex: hex), from: id) }
        return reading
    }
}
