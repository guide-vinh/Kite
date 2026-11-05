import Foundation

/// A `TerminalStyle` in 12 bytes instead of 14 (round B3 of brief T17), for scrollback style runs: with the 16-bit
/// start a run takes 14 bytes instead of 16. Each colour is its 26 packed bits (`TerminalColor.packedBits`), split
/// into a 16-bit low half, an 8-bit high byte and a 2-bit kind in `kinds`, so the struct needs no 4-byte alignment.
/// The encoding is one to one, so two packed styles are equal exactly when their styles are.
struct TerminalPackedStyle: Sendable, Equatable, BitwiseCopyable {
    private enum Shift {
        static let high: UInt32 = 16
        static let kind: UInt32 = 24
        /// Bits per colour kind in `kinds`.
        static let kindField: UInt8 = 2
    }

    private static let kindMask: UInt8 = 0b11

    private var foregroundLow: UInt16
    private var backgroundLow: UInt16
    private var underlineColorLow: UInt16
    private var foregroundHigh: UInt8
    private var backgroundHigh: UInt8
    private var underlineColorHigh: UInt8
    /// The colour kinds: foreground in bits 0–1, background in bits 2–3, underline colour in bits 4–5.
    private var kinds: UInt8
    private var attributes: UInt8
    private var underline: UInt8

    init(_ style: TerminalStyle) {
        let foreground = style.foreground.packedBits
        let background = style.background.packedBits
        let underlineColor = style.underlineColor.packedBits
        foregroundLow = UInt16(truncatingIfNeeded: foreground)
        backgroundLow = UInt16(truncatingIfNeeded: background)
        underlineColorLow = UInt16(truncatingIfNeeded: underlineColor)
        foregroundHigh = UInt8(truncatingIfNeeded: foreground >> Shift.high)
        backgroundHigh = UInt8(truncatingIfNeeded: background >> Shift.high)
        underlineColorHigh = UInt8(truncatingIfNeeded: underlineColor >> Shift.high)
        kinds = Self.kind(of: foreground) | Self.kind(of: background) << Shift.kindField
            | Self.kind(of: underlineColor) << (Shift.kindField * 2)
        attributes = style.attributes.rawValue
        underline = style.underline.rawValue
    }

    /// The style this value encodes.
    var style: TerminalStyle {
        TerminalStyle(
            foreground: Self.color(kind: kinds, high: foregroundHigh, low: foregroundLow),
            background: Self.color(kind: kinds >> Shift.kindField, high: backgroundHigh, low: backgroundLow),
            underlineColor: Self.color(
                kind: kinds >> (Shift.kindField * 2), high: underlineColorHigh, low: underlineColorLow
            ),
            underline: TerminalUnderlineStyle(rawValue: underline) ?? .none,
            attributes: TerminalStyleAttributes(rawValue: attributes)
        )
    }

    /// True when the underline colour is the default (then a run fits `TerminalCompactStyleRun`).
    var hasDefaultUnderlineColor: Bool {
        kinds >> (Shift.kindField * 2) & Self.kindMask == Self.kind(of: TerminalColor.default.packedBits)
    }

    private static func kind(of bits: UInt32) -> UInt8 {
        UInt8(truncatingIfNeeded: bits >> Shift.kind) & kindMask
    }

    /// The colour of kind `kind` (its low 2 bits), high byte `high` and low half `low`.
    private static func color(kind: UInt8, high: UInt8, low: UInt16) -> TerminalColor {
        TerminalColor(
            packedBits: UInt32(kind & kindMask) << Shift.kind | UInt32(high) << Shift.high | UInt32(low)
        )
    }
}
