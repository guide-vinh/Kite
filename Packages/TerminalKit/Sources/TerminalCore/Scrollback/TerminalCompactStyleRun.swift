import Foundation

/// A style run in 10 bytes instead of 14 (round B3 of brief T17), for scrollback lines none of whose runs has an
/// underline colour (SGR 58), which is most lines: a 64-bit word with the start column (10 bits), the foreground and
/// the background (26 bits each, `TerminalColor.packedBits`), then a 16-bit word with the attributes (low byte) and
/// the underline style (high byte). One to one for the runs it accepts (`fits`).
struct TerminalCompactStyleRun: Sendable, Equatable {
    /// Bytes per compact run: the 64-bit and the 16-bit word.
    static let size = MemoryLayout<UInt64>.size + MemoryLayout<UInt16>.size

    private enum Shift {
        static let foreground: UInt64 = 10
        static let background: UInt64 = foreground + UInt64(TerminalColor.packedBitCount)
        static let underline: UInt16 = 8
    }

    private static let startMask: UInt64 = 1 << Shift.foreground - 1
    private static let colorMask: UInt64 = 1 << UInt64(TerminalColor.packedBitCount) - 1
    private static let byteMask: UInt16 = 0xFF

    let word: UInt64
    let extra: UInt16

    /// True when `run` can be stored compact: no underline colour, and a start below 2^10 (`maxColumns` is 1024).
    static func fits(_ run: TerminalStyleRun) -> Bool {
        run.hasDefaultUnderlineColor && UInt64(run.start) <= startMask
    }

    /// `run` packed; it must `fit` (else its underline colour is dropped).
    init(_ run: TerminalStyleRun) {
        let style = run.style
        word = UInt64(run.start) & Self.startMask | UInt64(style.foreground.packedBits) << Shift.foreground
            | UInt64(style.background.packedBits) << Shift.background
        extra = UInt16(style.attributes.rawValue) | UInt16(style.underline.rawValue) << Shift.underline
    }

    init(word: UInt64, extra: UInt16) {
        self.word = word
        self.extra = extra
    }

    /// The start column, read from the first word alone.
    static func start(of word: UInt64) -> Int {
        Int(word & startMask)
    }

    /// The run this value encodes.
    var run: TerminalStyleRun {
        TerminalStyleRun(start: UInt16(truncatingIfNeeded: Self.start(of: word)), style: style)
    }

    /// The style of the run this value encodes.
    var style: TerminalStyle {
        TerminalStyle(
            foreground: color(at: Shift.foreground),
            background: color(at: Shift.background),
            underline: TerminalUnderlineStyle(rawValue: UInt8(truncatingIfNeeded: extra >> Shift.underline)) ?? .none,
            attributes: TerminalStyleAttributes(rawValue: UInt8(truncatingIfNeeded: extra & Self.byteMask))
        )
    }

    /// The colour whose packed bits start at bit `shift` of `word`.
    private func color(at shift: UInt64) -> TerminalColor {
        TerminalColor(packedBits: UInt32(truncatingIfNeeded: word >> shift & Self.colorMask))
    }
}
