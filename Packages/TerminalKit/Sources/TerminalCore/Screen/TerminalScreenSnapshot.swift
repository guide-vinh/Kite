import Foundation

/// A diff-friendly text snapshot of a screen (spec "Test strategy" B), for golden tests.
///
/// Format, one line each, every line ending in `\n`:
/// ```
/// size 10x3 cursor 1,4 visible screen=normal scrollback=0 region=1-3 modes=DECAWM,DECTCEM charset=B,B,G0
/// |abc       |
/// |中文a     |  wrap
/// |          |
/// ```
/// - Header: `size <columns>x<rows>`; `cursor <row>,<column>` 1-based; `visible` or `hidden` (DECTCEM), then
///   `pending-wrap` when the flag is set; `screen=normal|alternate`; `scrollback=<lines>` (0 until T6);
///   `region=<top>-<bottom>` 1-based; `modes=` the set modes in the order DECAWM, DECOM, DECTCEM, IRM, LNM, or `-`
///   when none; `charset=<G0>,<G1>,<active>` with designations `B` or `0` and the active set `G0` or `G1`.
/// - One line per row: `|`, the cells, `|`. A narrow cell writes its scalar or whole cluster; a wide head writes its
///   character and its tail writes nothing; a blank writes a space. A soft-wrapped row is followed by `  wrap`.
///   A C0, C1 or DEL scalar in a cell (which should never happen) is written as `\u{XXXX}`.
public enum TerminalScreenSnapshot {
    private enum Escape {
        static let c0Last: UInt32 = 0x1F
        static let deleteFirst: UInt32 = 0x7F
        static let c1Last: UInt32 = 0x9F
        static let hexRadix = 16
        static let minimumHexDigits = 4
    }

    /// Scrollback lines; always 0 until T6 adds scrollback.
    private static let scrollbackLines = 0

    public static func text(of screen: TerminalScreen) -> String {
        var text = header(of: screen) + "\n"
        for index in 0 ..< screen.rows {
            text += line(of: screen.row(at: index)) + "\n"
        }
        return text
    }

    private static func header(of screen: TerminalScreen) -> String {
        var parts = ["size \(screen.columns)x\(screen.rows)"]
        parts.append("cursor \(screen.cursor.row + 1),\(screen.cursor.column + 1)")
        parts.append(screen.modes.cursorVisible ? "visible" : "hidden")
        if screen.isWrapPending {
            parts.append("pending-wrap")
        }
        parts.append("screen=" + (screen.isAlternateScreenActive ? "alternate" : "normal"))
        parts.append("scrollback=\(scrollbackLines)")
        parts.append("region=\(screen.scrollTop + 1)-\(screen.scrollBottom + 1)")
        parts.append("modes=" + modeList(screen.modes))
        parts.append("charset=" + charsetText(screen.charsets))
        return parts.joined(separator: " ")
    }

    private static func modeList(_ modes: TerminalModes) -> String {
        let named: [(String, Bool)] = [
            ("DECAWM", modes.autowrap), ("DECOM", modes.originMode), ("DECTCEM", modes.cursorVisible),
            ("IRM", modes.insert), ("LNM", modes.lineFeedNewLine),
        ]
        let set = named.filter(\.1).map(\.0)
        return set.isEmpty ? "-" : set.joined(separator: ",")
    }

    private static func charsetText(_ charsets: TerminalCharsets) -> String {
        let g0 = String(UnicodeScalar(charsets.g0Designator))
        let g1 = String(UnicodeScalar(charsets.g1Designator))
        return g0 + "," + g1 + "," + (charsets.isG1Active ? "G1" : "G0")
    }

    private static func line(of row: TerminalRow) -> String {
        var text = "|"
        for cell in row.cells where cell.width != .wideTail {
            for scalar in row.characters(of: cell) {
                append(scalar, to: &text)
            }
        }
        text += "|"
        if row.isSoftWrapped {
            text += "  wrap"
        }
        return text
    }

    private static func append(_ scalar: Unicode.Scalar, to text: inout String) {
        let value = scalar.value
        let isControl = value <= Escape.c0Last || (value >= Escape.deleteFirst && value <= Escape.c1Last)
        guard isControl else {
            text.unicodeScalars.append(scalar)
            return
        }
        var hex = String(value, radix: Escape.hexRadix, uppercase: true)
        while hex.count < Escape.minimumHexDigits {
            hex = "0" + hex
        }
        text += "\\u{\(hex)}"
    }
}
