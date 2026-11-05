import Foundation

/// A colour as 26 bits (round B3 of brief T17, for the packed styles of scrollback lines): a 2-bit kind (default,
/// indexed, truecolor) above a 24-bit value (the index, or red, green and blue). One to one: equal bits, equal colours.
extension TerminalColor {
    private enum Kind {
        static let `default`: UInt32 = 0
        static let indexed: UInt32 = 1
        static let rgb: UInt32 = 2
        static let mask: UInt32 = 0b11
    }

    /// Bits per packed colour.
    static let packedBitCount: UInt32 = 26
    /// Bits of the value below the kind.
    private static let valueBitCount: UInt32 = 24
    private static let valueMask: UInt32 = 1 << valueBitCount - 1
    private static let byteBits: UInt32 = 8

    var packedBits: UInt32 {
        switch self {
        case .default:
            Kind.default << Self.valueBitCount
        case let .indexed(index):
            Kind.indexed << Self.valueBitCount | UInt32(index)
        case let .rgb(red, green, blue):
            Kind.rgb << Self.valueBitCount | UInt32(red) << (Self.byteBits * 2) | UInt32(green) << Self.byteBits
                | UInt32(blue)
        }
    }

    /// The colour of `packedBits` (bits above the 26 are ignored; an unknown kind is the default colour).
    init(packedBits: UInt32) {
        let value = packedBits & Self.valueMask
        switch packedBits >> Self.valueBitCount & Kind.mask {
        case Kind.indexed:
            self = .indexed(UInt8(truncatingIfNeeded: value))
        case Kind.rgb:
            self = .rgb(
                red: UInt8(truncatingIfNeeded: value >> (Self.byteBits * 2)),
                green: UInt8(truncatingIfNeeded: value >> Self.byteBits),
                blue: UInt8(truncatingIfNeeded: value)
            )
        default:
            self = .default
        }
    }
}
