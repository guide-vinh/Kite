import Foundation

/// A scrollback line as a drawable row (brief T11 A3), so the renderer draws it exactly like a screen row: styles,
/// wide characters, clusters and links. The stored representation is unchanged.
public extension TerminalScrollbackLine {
    /// This line as a row of `columns` cells (at least 0): the stored cells, then default blanks. Styles and links
    /// get local ids in the order they first appear (style 0 = default, link 0 = none). A wide character whose tail
    /// would fall past `columns` is drawn as a blank.
    func displayRow(columns: Int) -> TerminalDisplayRow {
        var builder = TerminalDisplayRowBuilder(columns: max(columns, 0))
        let end = min(self.columns, builder.row.columns)
        var column = 0
        while column < end {
            let styleID = builder.localID(of: style(at: column))
            let linkID = hyperlink(at: column).map { builder.localID(of: $0) } ?? TerminalCell.noLinkID
            builder.write(
                characters(at: column),
                width: width(at: column),
                at: column,
                styleID: styleID,
                linkID: linkID
            )
            column += 1
        }
        builder.row.isSoftWrapped = isSoftWrapped
        builder.row.hasWrapPadding = endsWithWrapPadding
        return TerminalDisplayRow(row: builder.row, styles: builder.styleTable, links: builder.linkTable)
    }
}
