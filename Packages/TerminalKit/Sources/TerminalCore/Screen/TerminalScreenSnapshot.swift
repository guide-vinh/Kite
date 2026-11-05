import Foundation

/// A diff-friendly text snapshot of a screen (spec "Test strategy" B), for golden tests.
///
/// Format, one line each, every line ending in `\n`:
/// ```
/// size 10x3 cursor 1,4 visible screen=normal scrollback=2 region=1-3 modes=DECAWM,DECTCEM charset=B,B,G0
/// ~|old line|
/// ~|older wrapped|  wrap
/// |abc       |
/// |中文a     |  wrap
/// |          |
/// styles ~1: c1-3 fg=idx(1)
/// styles r1: c1-3 fg=#c0ffee bold; c5-5 bg=idx(4)
/// ```
/// - Header: `size <columns>x<rows>`; `cursor <row>,<column>` 1-based; `visible` or `hidden` (DECTCEM), then
///   `pending-wrap` when the flag is set; `screen=normal|alternate`; `scrollback=<lines>` (the lines held);
///   `region=<top>-<bottom>` 1-based; `modes=` the set modes in the order DECAWM, DECOM, DECTCEM, IRM, LNM, or `-`
///   when none; `charset=<G0>,<G1>,<active>` with designations `B` or `0` and the active set `G0` or `G1`. Then,
///   only when not at their defaults, in this order (T7): `keys=` the set ones of `DECCKM,DECKPAM`;
///   `mouse=<1000|1002|1003>` plus `,sgr` with mode 1006 (or `mouse=sgr` alone when tracking is off);
///   `report=` the set ones of `1004,2004,2026,no-1007,DECSCNM` (`no-1007`: alternate scroll is off); and
///   `cursor-style=<block|underline|bar>-<blink|steady>` when it differs from the configured default.
/// - Only with `includeScrollback`: one line per scrollback line, oldest first: `~|`, its stored cells (trailing
///   default blanks trimmed), `|`, then `  wrap` (or `  wrap pad`) when soft-wrapped.
/// - One line per row: `|`, the cells, `|`. A narrow cell writes its scalar or whole cluster; a wide head writes its
///   character and its tail writes nothing; a blank writes a space. A soft-wrapped row is followed by `  wrap`, or
///   by `  wrap pad` when its last cell is wrap padding (brief T13; the same for scrollback lines).
///   A C0, C1 or DEL scalar in a cell (which should never happen) is written as `\u{XXXX}`.
/// - Then style lines, only for lines with a cell whose style is not the default: first the scrollback lines
///   (`styles ~<n>: `, n 1-based from the oldest, only with `includeScrollback`), then the rows
///   (`styles r<row>: `, 1-based), each followed by the runs `StyleSnapshotText.runs` writes.
/// - Then link lines (T7 round B), only for lines with a linked cell, as runs of equal links
///   `c<a>-<b> -> <link>` (1-based inclusive columns, a wide tail is a column) joined by `; `: first the scrollback
///   lines (`links ~<n>: `, only with `includeScrollback`, the link written as `<uri>` plus ` id=<id>` when it has
///   one), then the rows (`links r<row>: `, the link written as its `linkID`). When a row has a link, a
///   `hyperlinks:` line follows, then one line `  <linkID> <uri>[ id=<id>]` per link id used on the screen shown,
///   ascending.
///
/// With every cell in the default style, no link and `includeScrollback` false, the output has no lines beyond the
/// header and the rows (the T4 format).
public enum TerminalScreenSnapshot {
    private enum Escape {
        static let c0Last: UInt32 = 0x1F
        static let deleteFirst: UInt32 = 0x7F
        static let c1Last: UInt32 = 0x9F
        static let hexRadix = 16
        static let minimumHexDigits = 4
    }

    private static let wrap = "  wrap"
    private static let wrapWithPadding = "  wrap pad"

    public static func text(of screen: TerminalScreen, includeScrollback: Bool = false) -> String {
        var text = header(of: screen) + "\n"
        var styleLines: [String] = []
        if includeScrollback {
            for index in 0 ..< screen.scrollbackCount {
                let line = screen.scrollbackLine(at: index)
                text += scrollbackText(of: line) + "\n"
                if let runs = StyleSnapshotText.runs(columns: line.columns, style: line.style(at:)) {
                    styleLines.append("styles ~\(index + 1): " + runs)
                }
            }
        }
        for index in 0 ..< screen.rows {
            text += line(of: screen.row(at: index)) + "\n"
            let runs = StyleSnapshotText.runs(columns: screen.columns) { screen.style(atRow: index, column: $0) }
            if let runs {
                styleLines.append("styles r\(index + 1): " + runs)
            }
        }
        for extraLine in styleLines + linkLines(of: screen, includeScrollback: includeScrollback) {
            text += extraLine + "\n"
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
        parts.append("scrollback=\(screen.scrollbackCount)")
        parts.append("region=\(screen.scrollTop + 1)-\(screen.scrollBottom + 1)")
        parts.append("modes=" + modeList(screen.modes))
        parts.append("charset=" + charsetText(screen.charsets))
        parts += inputModeTokens(of: screen)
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
            text += row.hasWrapPadding ? wrapWithPadding : wrap
        }
        return text
    }

    private static func scrollbackText(of line: TerminalScrollbackLine) -> String {
        var text = "~|"
        for column in 0 ..< line.columns where line.width(at: column) != .wideTail {
            for scalar in line.characters(at: column) {
                append(scalar, to: &text)
            }
        }
        text += "|"
        if line.isSoftWrapped {
            text += line.endsWithWrapPadding ? wrapWithPadding : wrap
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
