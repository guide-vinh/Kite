import Foundation

/// Reflow on a width change (brief T13, TE-SCR-10): the normal screen and the scrollback are wrapped again at the new
/// width whichever screen is shown; the alternate screen is cropped or padded as a rows-only resize does it.
extension TerminalScreen {
    /// Reflows to `newColumns` × `newRows` (both already clamped, `newColumns` different from `columns`).
    ///
    /// The anchor that places the normal grid is the cursor while the normal screen is shown; while the alternate
    /// screen is shown it is the normal screen's saved cursor (what `?1049l` restores), or the shared cursor when
    /// none was saved. A full screen stays bottom-anchored (rows come back from the scrollback on widening); a screen
    /// that was not full keeps its top row (fix round 2), so a width change after `clear` does not bring history back
    /// onto the screen. The normal screen's saved cursor is mapped like the cursor and clamped to the grid when its
    /// line left the grid. The scrollback is rebuilt (reported as cleared, then every line added).
    mutating func reflow(columns newColumns: Int, rows newRows: Int) {
        let isNormalShown = !isAlternateScreenActive
        let normalSaved = isNormalShown ? savedCursor : inactiveSavedCursor
        let shownCursor = ReflowTarget(position: cursor, isWrapPending: isWrapPending)
        let anchor = isNormalShown ? shownCursor : normalSaved.map(ReflowTarget.init) ?? shownCursor
        var reflow = TerminalReflow(
            columns: newColumns,
            rows: newRows,
            scrollback: scrollback,
            grid: isNormalShown ? grid : inactiveGrid,
            styles: styles,
            links: hyperlinks
        )
        // A line editor (zsh, bash, fish) turns bracketed paste on while it waits at its prompt and redraws the
        // prompt on SIGWINCH from the row it last drew it on (brief G1-B2).
        reflow.keepsAnchorLine = isNormalShown && modes.bracketedPaste
        let result = reflow.run(anchor: anchor, saved: normalSaved.map(ReflowTarget.init))
        let alternateDroppedTop = max(cursor.row - (newRows - 1), 0)
        let alternateGrid = Self.resized(
            isNormalShown ? inactiveGrid : grid,
            columns: newColumns,
            rows: newRows,
            droppingTop: alternateDroppedTop
        )
        columns = newColumns
        rows = newRows
        var fixes: [ReflowCellFix] = []
        let normalGrid = makeGrid(result.gridRows, fixes: &fixes)
        install(normalGrid, alternateGrid, droppedTop: alternateDroppedTop, result: result)
        replaceScrollback(with: result.scrollbackLines)
        apply(fixes, keys: reflow.keys)
    }

    /// Installs both grids and every cursor: the normal screen's from `result`, the alternate screen's clamped after
    /// `droppedTop` rows left its top.
    private mutating func install(
        _ normalGrid: ContiguousArray<TerminalRow>,
        _ alternateGrid: ContiguousArray<TerminalRow>,
        droppedTop: Int,
        result: ReflowResult
    ) {
        if isAlternateScreenActive {
            grid = alternateGrid
            inactiveGrid = normalGrid
            cursor.row -= droppedTop
            (cursor, isWrapPending) = clamped(cursor, isWrapPending: isWrapPending)
            savedCursor = savedCursor.map(clamped)
            inactiveSavedCursor = inactiveSavedCursor.map { mapped($0, to: result.saved) }
        } else {
            grid = normalGrid
            inactiveGrid = alternateGrid
            (cursor, isWrapPending) = cursorPosition(result.anchor)
            savedCursor = savedCursor.map { mapped($0, to: result.saved) }
            inactiveSavedCursor = inactiveSavedCursor.map(clamped)
        }
    }

    /// The cursor and pending-wrap flag for `position` (grid coordinates, already inside the grid's rows): a column
    /// at the width is a pending wrap on the last column.
    private func cursorPosition(_ position: ReflowPosition) -> (TerminalCursorPosition, Bool) {
        let row = min(max(position.row, 0), rows - 1)
        let isWrapPending = position.column >= columns
        return (TerminalCursorPosition(row: row, column: min(position.column, columns - 1)), isWrapPending)
    }

    /// `saved` moved to `position`; when its line left the grid (or it was not found) it is clamped to the grid.
    private func mapped(_ saved: TerminalSavedCursor, to position: ReflowPosition?) -> TerminalSavedCursor {
        var saved = saved
        guard let position else {
            return clamped(saved)
        }
        (saved.position, saved.isWrapPending) = cursorPosition(position)
        return saved
    }

    /// Replaces the scrollback with `lines` (oldest first, already within the caps) and reports it as cleared and
    /// refilled.
    private mutating func replaceScrollback(with lines: [TerminalScrollbackLine]) {
        let hadLines = scrollback.count > 0
        var rebuilt = TerminalScrollback(lineCap: scrollback.lineCap, byteCap: scrollback.byteCap)
        for line in lines {
            rebuilt.append(line)
        }
        scrollback = rebuilt
        scrollbackMarks.rebuild(from: lines.suffix(rebuilt.count), firstLine: firstLineNumber)
        guard hadLines || rebuilt.count > 0 else {
            return
        }
        scrollbackCleared = true
        scrollbackLinesAdded = rebuilt.count
    }
}
