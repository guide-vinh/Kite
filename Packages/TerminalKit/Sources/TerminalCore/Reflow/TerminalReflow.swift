import Foundation

/// Reflows the normal screen and the scrollback to a new width (brief T13, ADR 0031 D4, TE-SCR-10). It reads a copy
/// of the screen's parts and returns the new rows and lines; `TerminalScreen.reflow` installs them.
///
/// The rows (scrollback lines, then grid rows) form one stream of logical lines. The lines that reach the grid are
/// wrapped first, front to back. Placement (fix round 2): the content end `E` is the later of the anchor and the last
/// row with content, at most `rows - 1` rows below the anchor (content further down is dropped, as a rows-only shrink
/// drops bottom rows; the anchor always stays on the screen). When the old screen was full (the later of the
/// anchor's row and the last row with content was its last row), the grid ends at `E`: a top above the stream pulls
/// rows back from the scrollback, and when the scrollback has fewer, the grid starts at the oldest row and blank rows
/// pad the bottom. Otherwise the grid's top is the row that holds the first cell of the old top row, scrolled down
/// only as far as `E` needs; nothing is pulled back. Rows above the top go to the scrollback. The older scrollback
/// lines are wrapped back to front and kept until the caps are reached, so the work stops at the oldest line kept.
///
/// While a line editor owns the cursor's line (`keepsAnchorLine`), the logical line holding the anchor is not wrapped
/// again (brief G1-B2, `TerminalReflow+CursorLine`): its grid rows are kept row for row, cropped or padded, so the
/// shell's SIGWINCH redraw starts on the prompt's first row.
struct TerminalReflow {
    let columns: Int
    let rows: Int
    let scrollback: TerminalScrollback
    /// The normal screen's rows.
    let grid: ContiguousArray<TerminalRow>
    let styles: TerminalStyleTable
    let links: TerminalHyperlinkTable
    /// True while a line editor owns the cursor's line (brief G1-B2): its logical line keeps its rows
    /// (`TerminalReflow+CursorLine`).
    var keepsAnchorLine = false
    /// Most cells of one logical line rejoined (SEC-02); tests pass a small cap.
    var lineCellCap = TerminalLimits.maxReflowLineCells
    /// The link keys handed out while reading; the result's rows refer to them.
    private(set) var keys = ReflowLinkKeys()
    /// The most cells one rejoined logical line held (tests: the cap holds, SEC-02).
    private(set) var largestLineCells = 0

    /// Reflows, carrying `anchor` (which decides the grid's place) and `saved` to their new positions.
    mutating func run(anchor: ReflowTarget, saved: ReflowTarget?) -> ReflowResult {
        let tail = wrapGridLines(targets: [anchor, .oldGridTop] + (saved.map { [$0] } ?? []))
        let gridTop = gridTop(
            anchorRow: tail.positions[0].row,
            oldTopRow: isOldScreenFull(anchorRow: anchor.row) ? nil : tail.positions[1].row,
            tail.lastContentRow
        )
        var budget = ReflowScrollbackBudget(lineCap: scrollback.lineCap, byteCap: scrollback.byteCap)
        var newestFirst: [TerminalScrollbackLine] = []
        for index in stride(from: gridTop - 1, through: 0, by: -1) {
            let line = storedLine(tail.rows[index])
            guard budget.admit(line) else {
                break
            }
            newestFirst.append(line)
        }
        var pulled: [ReflowRow] = []
        wrapScrollbackLines(before: tail.firstSource, need: max(-gridTop, 0), &pulled, &newestFirst, &budget)
        let tailStart = max(gridTop, 0)
        let tailEnd = max(min(tailStart + rows - pulled.count, tail.rows.count), tailStart)
        var gridRows = Array(pulled.reversed()) + tail.rows[tailStart ..< tailEnd]
        gridRows += repeatElement(ReflowRow(), count: rows - gridRows.count)
        let shift = pulled.count - tailStart
        let moved = tail.positions.map { ReflowPosition(row: $0.row + shift, column: $0.column) }
        return ReflowResult(
            gridRows: gridRows,
            scrollbackLines: newestFirst.reversed(),
            anchor: moved[0],
            saved: saved == nil ? nil : moved.last
        )
    }

    /// The stream row (counted in the wrapped grid lines; negative reaches into the older scrollback) shown on the
    /// grid's top row (fix round 2). `end` is the last row that must stay visible; the anchor always does. A full old
    /// screen (`oldTopRow == nil`) ends at `end`; otherwise the old top row stays on top while `end` fits.
    private func gridTop(anchorRow: Int, oldTopRow: Int?, _ lastContentRow: Int?) -> Int {
        let end = min(max(anchorRow, lastContentRow ?? anchorRow), anchorRow + rows - 1)
        guard let oldTopRow, end <= oldTopRow + rows - 1 else {
            return end - rows + 1
        }
        return oldTopRow
    }

    /// True when the later of the anchor's row and the last row with content was the old grid's last row (brief fix
    /// round 2; the old row count, also when the rows change in the same resize).
    private func isOldScreenFull(anchorRow: Int) -> Bool {
        let lastContentRow = grid.lastIndex { row in !row.cells.allSatisfy(\.isDefaultBlank) } ?? anchorRow
        return max(anchorRow, lastContentRow) == grid.count - 1
    }

    /// Wraps the logical lines that reach the grid (the first may start in the scrollback), except the line of the
    /// anchor (`targets[0]`), whose rows are kept (`TerminalReflow+CursorLine`). Returns their rows, the targets'
    /// positions (rows counted in the returned rows), the last row with content, and the index of the first
    /// scrollback line used.
    private mutating func wrapGridLines(
        targets: [ReflowTarget]
    ) -> (rows: [ReflowRow], positions: [ReflowPosition], lastContentRow: Int?, firstSource: Int) {
        let count = scrollback.count
        let first = lineStart(before: count, cells: firstGridLineCells())
        let end = count + grid.count
        let kept = keepsAnchorLine ? cursorLineRows(anchorRow: targets.first?.row ?? 0) : 0 ..< 0
        var rows: [ReflowRow] = []
        var positions = [ReflowPosition](repeating: ReflowPosition(row: 0, column: 0), count: targets.count)
        var line = ReflowLine()
        var lineTargets: [(index: Int, offset: Int)] = []
        var hasSources = false
        for source in first ..< end {
            if kept.contains(source - count) {
                if hasSources {
                    wrap(&line, &lineTargets, into: &rows, &positions)
                    hasSources = false
                }
                keep(row: source - count, targets: targets, into: &rows, &positions)
                continue
            }
            appendSource(source, scrollbackCount: count, targets: targets, to: &line, &lineTargets)
            hasSources = true
            if source + 1 < end, isSoftWrapped(source, scrollbackCount: count) {
                continue
            }
            wrap(&line, &lineTargets, into: &rows, &positions)
            hasSources = false
        }
        return (rows, positions, rows.lastIndex { $0.hasContent }, first)
    }

    /// Wraps `line` onto the end of `rows`, placing its targets, and starts the next line.
    private mutating func wrap(
        _ line: inout ReflowLine,
        _ lineTargets: inout [(index: Int, offset: Int)],
        into rows: inout [ReflowRow],
        _ positions: inout [ReflowPosition]
    ) {
        largestLineCells = max(largestLineCells, line.cells.count)
        let wrapped = ReflowWrapper.wrap(line, columns: columns, targets: lineTargets.map(\.offset))
        for (target, position) in zip(lineTargets, wrapped.positions) {
            positions[target.index] = ReflowPosition(row: rows.count + position.row, column: position.column)
        }
        rows += wrapped.rows
        line = ReflowLine()
        lineTargets = []
    }

    /// Adds grid row `row` of the cursor's line to `rows` as it is (cropped or padded), placing the targets on it.
    private func keep(
        row: Int,
        targets: [ReflowTarget],
        into rows: inout [ReflowRow],
        _ positions: inout [ReflowPosition]
    ) {
        for (index, target) in targets.enumerated() where target.row == row {
            positions[index] = ReflowPosition(row: rows.count, column: keptColumn(of: target))
        }
        rows.append(keptRow(row))
    }

    /// Appends source row `source` (a scrollback line below `scrollbackCount`, else a grid row) to `line`, noting the
    /// offset of each target on that grid row and keeping the blanks up to its cell.
    private mutating func appendSource(
        _ source: Int,
        scrollbackCount: Int,
        targets: [ReflowTarget],
        to line: inout ReflowLine,
        _ lineTargets: inout [(index: Int, offset: Int)]
    ) {
        let start = line.columns
        guard source >= scrollbackCount else {
            line.append(scrollbackLine: scrollback.line(at: source), keys: &keys)
            return
        }
        let row = source - scrollbackCount
        continueLink(of: &line, into: grid[row])
        line.append(row: grid[row], styles: styles)
        for (index, target) in targets.enumerated() where target.row == row {
            let offset = start + target.column + (target.isWrapPending ? 1 : 0)
            lineTargets.append((index, offset))
            if target.keepsBlanks {
                line.keep(through: offset)
            }
        }
    }

    /// When `line` ends in a scrollback link run and `row` starts with a grid link of the same value, the run is
    /// the start of that link: its cells take the grid link's id, so a link that left the grid comes back whole.
    private func continueLink(of line: inout ReflowLine, into row: TerminalRow) {
        guard let lastKey = line.cells.last?.linkKey, lastKey < ReflowLinkKeys.none,
              let firstID = row.cells.first?.linkID, firstID != TerminalCell.noLinkID,
              let link = links.link(for: firstID), keys.link(for: lastKey, table: links) == link
        else {
            return
        }
        line.replaceTrailingLinkKey(lastKey, with: ReflowLinkKeys.key(forLinkID: firstID))
    }

    private func isSoftWrapped(_ source: Int, scrollbackCount: Int) -> Bool {
        source < scrollbackCount ? scrollback.line(at: source).isSoftWrapped : grid[source - scrollbackCount]
            .isSoftWrapped
    }

    /// Wraps the scrollback lines before `end` back to front: the newest `need` rows go to `pulled` (newest first),
    /// the rest to `lines` (newest first) while `budget` admits them. Stops when neither wants more.
    private mutating func wrapScrollbackLines(
        before end: Int,
        need: Int,
        _ pulled: inout [ReflowRow],
        _ lines: inout [TerminalScrollbackLine],
        _ budget: inout ReflowScrollbackBudget
    ) {
        var lineEnd = end
        while lineEnd > 0, pulled.count < need || !budget.isClosed {
            let last = lineEnd - 1
            let lineStart = lineStart(before: last, cells: Self.reflowCells(of: scrollback.line(at: last)))
            var line = ReflowLine()
            for index in lineStart ..< lineEnd {
                line.append(scrollbackLine: scrollback.line(at: index), keys: &keys)
            }
            largestLineCells = max(largestLineCells, line.cells.count)
            for row in ReflowWrapper.wrap(line, columns: columns, targets: []).rows.reversed() {
                if pulled.count < need {
                    pulled.append(row)
                    continue
                }
                let stored = storedLine(row)
                guard budget.admit(stored) else {
                    return
                }
                lines.append(stored)
            }
            lineEnd = lineStart
        }
    }

    private func storedLine(_ row: ReflowRow) -> TerminalScrollbackLine {
        TerminalScrollbackLine(reflowRow: row, columns: columns, keys: keys, links: links)
    }
}
