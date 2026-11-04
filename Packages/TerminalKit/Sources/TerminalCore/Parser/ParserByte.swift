import Foundation

/// Named byte values and ranges of the DEC/ANSI parser grammar (ECMA-48 §5; DEC parser state diagram).
enum ParserByte {
    // MARK: C0 controls

    /// The whole C0 control range.
    static let c0Range: ClosedRange<UInt8> = 0x00 ... 0x1F
    /// BEL: ends an OSC string.
    static let bel: UInt8 = 0x07
    /// CAN: aborts any sequence or string.
    static let can: UInt8 = 0x18
    /// SUB: aborts any sequence or string.
    static let sub: UInt8 = 0x1A
    /// ESC: starts an escape sequence (or ST inside a string).
    static let esc: UInt8 = 0x1B
    /// DEL: ignored everywhere.
    static let del: UInt8 = 0x7F

    // MARK: Sequence grammar

    /// Printable ASCII, SP to `~`.
    static let printableRange: ClosedRange<UInt8> = 0x20 ... 0x7E
    /// Intermediate bytes, SP to `/`.
    static let intermediateRange: ClosedRange<UInt8> = 0x20 ... 0x2F
    /// Parameter digits `0`–`9`.
    static let digitRange: ClosedRange<UInt8> = 0x30 ... 0x39
    /// `0`, the value of the first digit.
    static let digitZero: UInt8 = 0x30
    /// `:` separates sub-parameters.
    static let subParameterSeparator: UInt8 = 0x3A
    /// `;` separates parameters.
    static let parameterSeparator: UInt8 = 0x3B
    /// Private markers `<` `=` `>` `?`.
    static let privateMarkerRange: ClosedRange<UInt8> = 0x3C ... 0x3F
    /// Parameter bytes `0`–`?` (digits, separators and markers).
    static let parameterRange: ClosedRange<UInt8> = 0x30 ... 0x3F
    /// Final bytes of an escape sequence, `0` to `~`.
    static let escFinalRange: ClosedRange<UInt8> = 0x30 ... 0x7E
    /// Final bytes of a CSI or DCS header, `@` to `~`.
    static let csiFinalRange: ClosedRange<UInt8> = 0x40 ... 0x7E
    /// Bytes with the high bit set (UTF-8 lead and continuation bytes).
    static let highBitRange: ClosedRange<UInt8> = 0x80 ... 0xFF
    /// Base of decimal parameter values.
    static let decimalBase = 10

    // MARK: 7-bit C1 forms (ESC + final)

    /// `ESC P`: DCS.
    static let dcsFinal: UInt8 = 0x50
    /// `ESC X`: SOS.
    static let sosFinal: UInt8 = 0x58
    /// `ESC [`: CSI.
    static let csiFinal: UInt8 = 0x5B
    /// `ESC \`: ST.
    static let stFinal: UInt8 = 0x5C
    /// `ESC ]`: OSC.
    static let oscFinal: UInt8 = 0x5D
    /// `ESC ^`: PM.
    static let pmFinal: UInt8 = 0x5E
    /// `ESC _`: APC.
    static let apcFinal: UInt8 = 0x5F

    // MARK: Decoded scalars

    /// Decoded C1 code points U+0080–U+009F, dropped in ground (ADR 0031 D3).
    static let c1ScalarRange: ClosedRange<UInt32> = c1ScalarFirst ... c1ScalarLast

    // MARK: Hot-path predicates

    // Plain comparisons instead of `ClosedRange.contains`, which is a generic call per byte in debug builds.

    /// True for 0x00–0x1F (`c0Range`).
    static func isC0(_ byte: UInt8) -> Bool {
        byte < printableFirst
    }

    /// True for 0x20–0x7E (`printableRange`).
    static func isPrintableASCII(_ byte: UInt8) -> Bool {
        byte >= printableFirst && byte < del
    }

    /// True for U+0080–U+009F (`c1ScalarRange`).
    static func isC1Scalar(_ value: UInt32) -> Bool {
        value >= c1ScalarFirst && value <= c1ScalarLast
    }

    private static let printableFirst: UInt8 = 0x20
    private static let c1ScalarFirst: UInt32 = 0x80
    private static let c1ScalarLast: UInt32 = 0x9F
}
