@testable import TerminalCore

/// The style table and scrollback invariants (brief T6 item 9, TE-SEC-06): the table within its cap, every style id
/// in use held by the table, compaction never changing what is shown, the scrollback within its line and byte caps,
/// and its byte count equal to the sum of its lines' estimates.
extension ScreenFuzzInvariants {
    static func styleAndScrollbackViolation(in screen: TerminalScreen) -> String? {
        let styles = screen.styles
        guard styles.count <= styles.maxCount, styles.style(for: TerminalCell.defaultStyleID) == .default else {
            return "style table holds \(styles.count) of \(styles.maxCount), or id 0 is not the default"
        }
        let cursorIDs = [screen.currentStyleID, screen.savedCursor?.styleID, screen.inactiveSavedCursor?.styleID]
        if let id = cursorIDs.compactMap(\.self).first(where: { !styles.contains($0) }) {
            return "cursor style id \(id) not in the table of \(styles.count)"
        }
        return scrollbackViolation(in: screen.scrollback)
    }

    /// Every cell's style id is held by the table. Checked once per run, not after every step: scanning every cell
    /// after every step doubled the grammar test's time in debug builds.
    static func cellStyleViolation(in screen: TerminalScreen) -> String? {
        let largestID = max(largestStyleID(in: screen.grid), largestStyleID(in: screen.inactiveGrid))
        guard Int(largestID) < screen.styles.count else {
            return "cell style id \(largestID) not in the table of \(screen.styles.count)"
        }
        return nil
    }

    /// The largest style id of any cell (a `while` loop over a buffer: closures and range iteration are slow in
    /// debug builds).
    private static func largestStyleID(in grid: ContiguousArray<TerminalRow>) -> UInt32 {
        var largest = TerminalCell.defaultStyleID
        for row in grid {
            row.cells.withUnsafeBufferPointer { cells in
                var column = 0
                while column < cells.count {
                    largest = max(largest, cells[column].styleID)
                    column += 1
                }
            }
        }
        return largest
    }

    /// Compacting the style table must not change what either screen, the cursors or the scrollback show.
    static func compactionViolation(in screen: TerminalScreen) -> String? {
        guard screen.styles.count > 1 else {
            // Only the default style: compaction has nothing to move (saves time in the random-bytes test).
            return nil
        }
        var compacted = screen
        compacted.compactStyles()
        let before = TerminalScreenSnapshot.text(of: screen, includeScrollback: true)
        let after = TerminalScreenSnapshot.text(of: compacted, includeScrollback: true)
        guard Array(before.utf8) == Array(after.utf8) else {
            return "compaction changed the snapshot:\n\(before)---\n\(after)"
        }
        guard cursorStyles(of: screen) == cursorStyles(of: compacted),
              inactiveStyles(of: screen) == inactiveStyles(of: compacted)
        else {
            return "compaction changed the cursor styles or the screen not shown"
        }
        return nil
    }

    private static func cursorStyles(of screen: TerminalScreen) -> [TerminalStyle?] {
        [screen.currentStyleID, screen.savedCursor?.styleID, screen.inactiveSavedCursor?.styleID].map { id in
            id.map { screen.styles.style(for: $0) }
        }
    }

    private static func inactiveStyles(of screen: TerminalScreen) -> [TerminalStyle] {
        screen.inactiveGrid.flatMap { row in row.cells.map { screen.style(of: $0) } }
    }

    private static func scrollbackViolation(in scrollback: TerminalScrollback) -> String? {
        guard scrollback.count <= scrollback.lineCap, scrollback.byteCount <= scrollback.byteCap else {
            return "scrollback \(scrollback.count) lines / \(scrollback.byteCount) bytes over its caps"
        }
        let sum = (0 ..< scrollback.count).reduce(0) { $0 + scrollback.line(at: $1).byteEstimate }
        guard sum == scrollback.byteCount else {
            return "scrollback byte count \(scrollback.byteCount) differs from its lines' sum \(sum)"
        }
        return nil
    }
}
