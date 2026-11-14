import Foundation

/// The normal buffer as plain text for the scrollback restore (brief 49 Peer 5, FR-TERM-25): the scrollback (oldest
/// first), then the normal screen's rows, also while the alternate screen is shown (a full-screen program's frames are
/// never part of it).
public extension TerminalScreen {
    /// Physical lines of the normal buffer: the scrollback's and the normal screen's rows.
    var normalBufferLineCount: Int {
        scrollbackCount + normalScreenRows.count
    }

    /// The physical line at `index` of the normal buffer (0 = the oldest scrollback line) as plain text; an empty
    /// hard-ended line outside `0 ..< normalBufferLineCount`.
    func normalBufferPlainTextLine(at index: Int) -> TerminalPlainTextLine {
        guard index >= 0, index < normalBufferLineCount else {
            return TerminalPlainTextLine(text: "", isSoftWrapped: false)
        }
        let line = index < scrollbackCount
            ? TerminalBufferLine(scrollbackLine: scrollbackLine(at: index), columns: columns)
            : TerminalBufferLine(row: normalScreenRows[index - scrollbackCount], links: hyperlinks)
        var scalars = String.UnicodeScalarView()
        for column in 0 ..< line.textEnd {
            if case .wideTail = line.width(at: column) {
                continue
            }
            scalars.append(contentsOf: line.characters(at: column))
        }
        return TerminalPlainTextLine(text: String(scalars), isSoftWrapped: line.isSoftWrapped)
    }

    /// The export of the normal buffer within the limits (`TerminalPlainTextExport`).
    func normalBufferPlainText(maxLines: Int, maxBytes: Int) -> String {
        let lines = TerminalPlainTextExport.tail(
            count: normalBufferLineCount, maxLines: maxLines, maxBytes: maxBytes,
            line: normalBufferPlainTextLine(at:)
        )
        return TerminalPlainTextExport.text(of: lines, maxLines: maxLines, maxBytes: maxBytes)
    }

    /// The normal screen's rows: the ones shown, or the ones kept aside while the alternate screen is shown.
    private var normalScreenRows: ContiguousArray<TerminalRow> {
        isAlternateScreenActive ? inactiveGrid : grid
    }
}
