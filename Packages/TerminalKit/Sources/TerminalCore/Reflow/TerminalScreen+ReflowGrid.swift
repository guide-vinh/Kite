import Foundation

/// Turning reflowed rows into the normal grid (brief T13 item 9). Styles get ids through the style table (a style the
/// grid already used has one); a full table, and every link of a scrollback run pulled back to the grid, wait until
/// the grid is installed, then go through `internStyle` and `storeHyperlink`, which compact the tables when due and
/// fall back to the default style / no link (counted in `droppedStyleCount` / `droppedHyperlinkCount`).
extension TerminalScreen {
    /// The grid rows for `rows` (the current width), noting in `fixes` the cells whose ids come later.
    mutating func makeGrid(_ rows: [ReflowRow], fixes: inout [ReflowCellFix]) -> ContiguousArray<TerminalRow> {
        var grid = ContiguousArray<TerminalRow>()
        grid.reserveCapacity(rows.count)
        var lastStyle = (style: TerminalStyle.default, id: UInt32?.some(TerminalCell.defaultStyleID))
        for (rowIndex, source) in rows.enumerated() {
            grid.append(makeRow(source, at: rowIndex, lastStyle: &lastStyle, fixes: &fixes))
        }
        return grid
    }

    /// One grid row for `source`. `lastStyle` caches the previous style's id (`nil` when the full table lacked it).
    private mutating func makeRow(
        _ source: ReflowRow,
        at rowIndex: Int,
        lastStyle: inout (style: TerminalStyle, id: UInt32?),
        fixes: inout [ReflowCellFix]
    ) -> TerminalRow {
        var row = TerminalRow(columns: columns)
        row.isSoftWrapped = source.isSoftWrapped
        row.hasWrapPadding = source.hasWrapPadding
        row.shellMarks = source.shellMarks
        var column = 0
        for cell in source.cells {
            if cell.style != lastStyle.style {
                lastStyle = (cell.style, styles.id(for: cell.style))
            }
            let isPulledLink = cell.linkKey < ReflowLinkKeys.none
            if lastStyle.id == nil || isPulledLink {
                fixes.append(ReflowCellFix(
                    row: rowIndex,
                    column: column,
                    isWide: cell.isWide,
                    style: lastStyle.id == nil ? cell.style : nil,
                    linkKey: isPulledLink ? cell.linkKey : ReflowLinkKeys.none
                ))
            }
            let linkID = cell.linkKey > ReflowLinkKeys.none
                ? UInt16(truncatingIfNeeded: cell.linkKey) : TerminalCell.noLinkID
            row.place(cell, at: column, styleID: lastStyle.id ?? TerminalCell.defaultStyleID, linkID: linkID)
            column += cell.columns
        }
        return row
    }

    /// Gives the cells of `fixes` (in the installed normal grid) their style and link ids. One intern per style and
    /// one stored link per scrollback run, so a fallback is counted once per style or run.
    mutating func apply(_ fixes: [ReflowCellFix], keys: ReflowLinkKeys) {
        var styleIDs: [TerminalStyle: UInt32] = [:]
        var compactions = styleCompactionCount
        var linkIDs: [Int: UInt16] = [:]
        for fix in fixes {
            var styleID: UInt32?
            if let style = fix.style {
                if let cached = styleIDs[style] {
                    styleID = cached
                } else {
                    let id = internStyle(style)
                    if styleCompactionCount != compactions {
                        // A compaction renumbered the ids cached so far.
                        styleIDs = [:]
                        compactions = styleCompactionCount
                    }
                    styleIDs[style] = id
                    styleID = id
                }
            }
            var linkID: UInt16?
            if fix.linkKey < ReflowLinkKeys.none {
                let id = linkIDs[fix.linkKey] ?? storeLink(for: fix.linkKey, keys: keys)
                linkIDs[fix.linkKey] = id
                linkID = id
            }
            setNormalIDs(of: fix, styleID: styleID, linkID: linkID)
        }
    }

    /// The id of the scrollback run `key`'s link, stored now (or `noLinkID` when the full table keeps it out).
    private mutating func storeLink(for key: Int, keys: ReflowLinkKeys) -> UInt16 {
        guard let link = keys.link(for: key, table: hyperlinks) else {
            return TerminalCell.noLinkID
        }
        return storeHyperlink(link)
    }

    private mutating func setNormalIDs(of fix: ReflowCellFix, styleID: UInt32?, linkID: UInt16?) {
        if isAlternateScreenActive {
            inactiveGrid[fix.row].setIDs(at: fix.column, isWide: fix.isWide, styleID: styleID, linkID: linkID)
        } else {
            grid[fix.row].setIDs(at: fix.column, isWide: fix.isWide, styleID: styleID, linkID: linkID)
        }
    }
}
