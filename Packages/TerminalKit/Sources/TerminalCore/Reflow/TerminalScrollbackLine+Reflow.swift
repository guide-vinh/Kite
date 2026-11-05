import Foundation

/// Reading a scrollback line's cells for reflow and storing a reflowed row (brief T13). A line stored from a reflowed
/// row equals the line stored from the same row on the screen (`init(row:styles:links:)`): the same trimming, the
/// same style runs (one per change of style) and link runs (one per change of link).
extension TerminalScrollbackLine {
    /// Appends the stored cells to `line`, walking the style and link runs once. Each link run gets a new key.
    func appendCells(to line: inout ReflowLine, keys: inout ReflowLinkKeys) {
        var styleRun = 0
        var linkRun = 0
        var style = TerminalStyle.default
        var linkKey = ReflowLinkKeys.none
        let count = columns
        var column = 0
        while column < count {
            while styleRun < styleRuns.count, Int(styleRuns[styleRun].start) <= column {
                style = styleRuns[styleRun].style
                styleRun += 1
            }
            while linkRun < linkRuns.count, Int(linkRuns[linkRun].start) <= column {
                linkKey = Self.key(for: linkRuns[linkRun], continuing: column == 0 ? line.cells.last : nil, &keys)
                linkRun += 1
            }
            var cell = ReflowCell.blank
            cell.style = style
            cell.linkKey = linkKey
            let characters = storedScalars(at: column)
            column += 1
            switch width(at: column - 1) {
            case .wideTail:
                line.append(cell)
                continue
            case .wideHead where column < count && width(at: column) == .wideTail:
                cell.isWide = true
                column += 1
            case .wideHead, .narrow:
                break
            }
            cell.scalar = characters.first ?? TerminalCell.blankScalar
            cell.cluster = characters.count > 1 ? Array(characters) : nil
            line.append(cell)
        }
    }

    /// The key of `run`: the key of `previous` (the cell before the line, for a run at column 0) when it is a
    /// scrollback run with the same link, so a link wrapped over several lines keeps one key; else a new key.
    private static func key(
        for run: TerminalLinkRun,
        continuing previous: ReflowCell?,
        _ keys: inout ReflowLinkKeys
    ) -> Int {
        if let previous, previous.linkKey < ReflowLinkKeys.none, let link = run.link,
           keys.runLink(for: previous.linkKey) == link
        {
            return previous.linkKey
        }
        return keys.key(forRun: run.link)
    }

    /// The scalars stored for the cell at `column` (empty for a wide tail).
    private func storedScalars(at column: Int) -> ArraySlice<Unicode.Scalar> {
        if widths.isEmpty {
            // A simple line: one scalar per cell.
            return scalars[column ... column]
        }
        let start = Int(scalarStarts[column])
        let end = column + 1 < scalarStarts.count ? Int(scalarStarts[column + 1]) : scalars.count
        return scalars[start ..< max(start, end)]
    }

    /// The stored form of `row`, a reflowed row of a screen `columns` wide: trailing default blanks trimmed, styles
    /// as values, links resolved through `keys` and `links`.
    init(reflowRow row: ReflowRow, columns: Int, keys: ReflowLinkKeys, links: TerminalHyperlinkTable) {
        var end = row.cells.count
        while end > 0, row.cells[end - 1].isDefaultBlank {
            end -= 1
        }
        var parts = ReflowLineParts()
        for cell in row.cells[0 ..< end] {
            parts.append(cell, link: keys.link(for: cell.linkKey, table: links))
        }
        self.init(
            scalars: parts.scalars,
            scalarStarts: parts.starts,
            widths: parts.widths,
            styleRuns: parts.hasStyle ? parts.styleRuns : [],
            linkRuns: parts.linkRuns,
            wrapColumns: row.isSoftWrapped ? columns : nil,
            endsWithWrapPadding: row.hasWrapPadding
        )
    }
}
