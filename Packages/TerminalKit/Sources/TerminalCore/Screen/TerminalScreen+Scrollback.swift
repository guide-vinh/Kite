import Foundation

/// The scrollback of the normal screen (ADR 0031 D4, TE-SCR-09, TE-SEQ-09).
///
/// Rows enter it when they leave the top of the normal screen while the scroll region's top margin is the first row
/// (LF, IND, NEL, autowrap, SU) and when a resize drops rows from the top. The alternate screen, IL/DL, RI and SD
/// never add to it. ED 3 and RIS clear it; DECSTR keeps it.
///
/// Absolute line numbers (brief T11 A1): `firstLineNumber` is the number of the oldest scrollback line. It grows by
/// one for every line the caps drop (or that a zero line cap never keeps) and by the cleared count on ED 3 and RIS,
/// so a line keeps its number while it scrolls from the screen into the scrollback and while older lines are
/// dropped. Absolute line `L` is scrollback index `L - firstLineNumber` when that is below `scrollbackCount`, else
/// screen row `L - firstLineNumber - scrollbackCount`. A reflow (width change) rebuilds the scrollback and leaves the
/// counter as it is: the reflowed lines get new numbers from the same base, and the view drops any selection on a
/// resize.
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

    /// The scrollback line cap: the one this screen was created with, or the last `setScrollbackLines(_:)`.
    var scrollbackLineCap: Int {
        scrollback.lineCap
    }

    /// Follows a Settings change of the scrollback length (brief KE-C item 3), clamped as in `init`. A lower length
    /// drops the oldest lines over it now: `firstLineNumber` advances past them (selection, marks and find handle
    /// it as when the cap drops lines on output) and the next changes redraw everything, so a view scrolled up into
    /// the dropped lines takes a frame and re-reads its rows. A higher length keeps every line.
    mutating func setScrollbackLines(_ lines: Int) {
        let cap = min(max(lines, TerminalDefaults.minScrollbackLines), TerminalDefaults.maxScrollbackLines)
        let dropped = scrollback.setLineCap(cap)
        guard dropped > 0 else {
            return
        }
        firstLineNumber += dropped
        scrollbackMarks.dropLines(before: firstLineNumber)
        needsFullRedraw = true
    }

    /// Adds `rows` (top first) to the scrollback; the caps may drop older lines.
    internal mutating func appendToScrollback(_ rows: some Sequence<TerminalRow>) {
        for row in rows {
            let countBefore = scrollback.count
            scrollback.append(TerminalScrollbackLine(row: row, styles: styles, links: hyperlinks))
            scrollbackLinesAdded += 1
            // The new line took one place; any line fewer than that was dropped by the caps.
            firstLineNumber += countBefore + 1 - scrollback.count
            scrollbackMarks.append(line: firstLineNumber + scrollback.count - 1, marks: row.shellMarks)
            scrollbackMarks.dropLines(before: firstLineNumber)
        }
    }

    /// ED 3: empties the scrollback, advances `firstLineNumber` past it and reports it in the next changes.
    internal mutating func clearScrollback() {
        firstLineNumber += scrollback.count
        scrollback.removeAll()
        scrollbackMarks.removeAll()
        scrollbackLinesAdded = 0
        scrollbackCleared = true
    }
}
