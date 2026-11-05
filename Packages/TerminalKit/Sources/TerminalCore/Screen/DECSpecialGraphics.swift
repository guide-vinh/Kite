import Foundation

/// The DEC Special Graphics character set (designator `0`, TE-SCR-11).
///
/// Source: DEC VT100 User Guide (EK-VT100-UG), table 3-9 "Special Graphics Characters", which maps the codes
/// 0x5F–0x7E to the glyphs named in the comments. The Unicode code points for those glyphs are our choice, written
/// from the glyph descriptions. Codes outside 0x5F–0x7E print as ASCII.
enum DECSpecialGraphics {
    /// The first code the set replaces (`_`).
    static let first: UInt32 = 0x5F
    /// The last code the set replaces (`~`).
    static let last: UInt32 = 0x7E

    /// Glyphs for 0x5F … 0x7E, in order.
    private static let table: ContiguousArray<Unicode.Scalar> = [
        "\u{00A0}", // 0x5F _  blank
        "\u{25C6}", // 0x60 `  diamond
        "\u{2592}", // 0x61 a  checkerboard
        "\u{2409}", // 0x62 b  HT symbol
        "\u{240C}", // 0x63 c  FF symbol
        "\u{240D}", // 0x64 d  CR symbol
        "\u{240A}", // 0x65 e  LF symbol
        "\u{00B0}", // 0x66 f  degree symbol
        "\u{00B1}", // 0x67 g  plus/minus
        "\u{2424}", // 0x68 h  NL symbol
        "\u{240B}", // 0x69 i  VT symbol
        "\u{2518}", // 0x6A j  lower-right corner
        "\u{2510}", // 0x6B k  upper-right corner
        "\u{250C}", // 0x6C l  upper-left corner
        "\u{2514}", // 0x6D m  lower-left corner
        "\u{253C}", // 0x6E n  crossing lines
        "\u{23BA}", // 0x6F o  horizontal line, scan 1
        "\u{23BB}", // 0x70 p  horizontal line, scan 3
        "\u{2500}", // 0x71 q  horizontal line, scan 5
        "\u{23BC}", // 0x72 r  horizontal line, scan 7
        "\u{23BD}", // 0x73 s  horizontal line, scan 9
        "\u{251C}", // 0x74 t  left "T"
        "\u{2524}", // 0x75 u  right "T"
        "\u{2534}", // 0x76 v  bottom "T"
        "\u{252C}", // 0x77 w  top "T"
        "\u{2502}", // 0x78 x  vertical bar
        "\u{2264}", // 0x79 y  less than or equal to
        "\u{2265}", // 0x7A z  greater than or equal to
        "\u{03C0}", // 0x7B {  pi
        "\u{2260}", // 0x7C |  not equal to
        "\u{00A3}", // 0x7D }  UK pound sign
        "\u{00B7}", // 0x7E ~  centered dot
    ]

    /// The glyph for `scalar` in this set; `scalar` itself outside 0x5F–0x7E.
    static func map(_ scalar: Unicode.Scalar) -> Unicode.Scalar {
        let value = scalar.value
        guard value >= first, value <= last else {
            return scalar
        }
        return table[Int(value - first)]
    }

    /// Number of glyphs in the set (32).
    static var count: Int {
        table.count
    }
}
