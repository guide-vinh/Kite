import Foundation

/// The scrollback of the normal screen (ADR 0031 D4, TE-SCR-09, TE-SEQ-09).
///
/// Rows enter it when they leave the top of the normal screen while the scroll region's top margin is the first row
/// (LF, IND, NEL, autowrap, SU) and when a resize drops rows from the top. The alternate screen, IL/DL, RI and SD
/// never add to it. ED 3 and RIS clear it; DECSTR keeps it.
public extension TerminalScreen {
    /// Lines in the scrollback.
    var scrollbackCount: Int {
        scrollback.count
    }

    /// The scrollback line at `index`, 0 = oldest; an index outside `0 ..< scrollbackCount` gives an empty line.
    func scrollbackLine(at index: Int) -> TerminalScrollbackLine {
        guard index >= 0, index < scrollback.count else {
            return TerminalScrollbackLine()
        }
        return scrollback.line(at: index)
    }

    /// The scrollback line cap this screen was created with.
    var scrollbackLineCap: Int {
        scrollback.lineCap
    }

    /// Adds `rows` (top first) to the scrollback; the caps may drop older lines.
    internal mutating func appendToScrollback(_ rows: some Sequence<TerminalRow>) {
        for row in rows {
            scrollback.append(TerminalScrollbackLine(row: row, styles: styles, links: hyperlinks))
            scrollbackLinesAdded += 1
        }
    }

    /// ED 3: empties the scrollback and reports it in the next changes.
    internal mutating func clearScrollback() {
        scrollback.removeAll()
        scrollbackLinesAdded = 0
        scrollbackCleared = true
    }
}
