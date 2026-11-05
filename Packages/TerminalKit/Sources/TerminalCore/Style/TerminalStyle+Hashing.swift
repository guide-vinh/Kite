import Foundation

/// A cheaper hash for `TerminalStyle` (round B1 of brief T17): the style table hashes a style for every SGR, and the
/// synthesized hash feeds the hasher once per enum tag and payload field. Here every field is packed into two words
/// (a function of the value, so equal styles hash equally) and the hasher is fed twice.
extension TerminalStyle {
    private enum Packing {
        /// Bits of one packed colour: a 2-bit kind, then up to 24 bits of payload.
        static let colourBits: UInt64 = 26
        static let payloadBits: UInt64 = 24
        static let byteBits: UInt64 = 8
        static let defaultKind: UInt64 = 0
        static let indexedKind: UInt64 = 1
        static let rgbKind: UInt64 = 2
    }

    public func hash(into hasher: inout Hasher) {
        hasher.combine(Self.pack(foreground) | Self.pack(background) << Packing.colourBits)
        let rest = Self.pack(underlineColor)
            | UInt64(underline.rawValue) << Packing.colourBits
            | UInt64(attributes.rawValue) << (Packing.colourBits + Packing.byteBits)
        hasher.combine(rest)
    }

    private static func pack(_ colour: TerminalColor) -> UInt64 {
        switch colour {
        case .default:
            Packing.defaultKind << Packing.payloadBits
        case let .indexed(index):
            Packing.indexedKind << Packing.payloadBits | UInt64(index)
        case let .rgb(red, green, blue):
            Packing.rgbKind << Packing.payloadBits | UInt64(red) << (2 * Packing.byteBits)
                | UInt64(green) << Packing.byteBits | UInt64(blue)
        }
    }
}
