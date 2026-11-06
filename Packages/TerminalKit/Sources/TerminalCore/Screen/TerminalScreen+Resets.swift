import Foundation

/// RIS, DECSTR and DECALN (TE-SEQ-04, -07).
extension TerminalScreen {
    /// The character DECALN fills the screen with.
    static let alignmentCharacter: Unicode.Scalar = "E"

    /// RIS (`ESC c`): both screens, modes, tab stops, charsets, region, saved cursors, the cursor and the style go
    /// back to power-on, with the normal screen shown; every mode (`TerminalModes()`) and the cursor style (the
    /// configured default) too. The style table, the link table (an open OSC 8 link ends) and the scrollback are
    /// emptied (their caps kept), `scrollbackCleared` is reported and `firstLineNumber` advances past the cleared
    /// lines. `bellCount`, `unhandledSequenceCount`, `ignoredSequenceCount`, `droppedStyleCount`,
    /// `droppedHyperlinkCount`, the pending `scrolledUp` count and the host state (configuration, replies already
    /// queued, dropped replies, title, working directory, changes not taken yet, clipboard counters) are kept, except
    /// the title stack, which is emptied; `needsFullRedraw` is set.
    mutating func fullReset() {
        var reset = TerminalScreen(
            columns: columns,
            rows: rows,
            scrollbackLineCap: scrollback.lineCap,
            maxScrollbackBytes: scrollback.byteCap,
            maxStyles: styles.maxCount,
            configuration: host.configuration,
            maxHyperlinks: hyperlinks.maxCount
        )
        reset.host = host
        reset.host.clearTitleStack()
        reset.bellCount = bellCount
        reset.unhandledSequenceCount = unhandledSequenceCount
        reset.ignoredSequenceCount = ignoredSequenceCount
        reset.droppedStyleCount = droppedStyleCount
        reset.droppedHyperlinkCount = droppedHyperlinkCount
        reset.scrolledUpLines = scrolledUpLines
        reset.scrollbackCleared = true
        reset.firstLineNumber = firstLineNumber + scrollbackCount
        reset.workDone = workDone
        reset.workBudget = workBudget
        self = reset
        // Both grids are replaced (and later written row by row as their shared storage is copied).
        noteWork(Self.resetWorkScreens * columns * rows)
    }

    /// Screens of work a RIS counts: the normal and the alternate grid.
    static let resetWorkScreens = 2

    /// DECSTR (`CSI ! p`), per the VT510 manual's soft reset table: DECTCEM on, IRM off, DECOM off, DECAWM off,
    /// DECCKM normal, keypad numeric (DECNKM), full margins, ASCII in G0 and G1 with G0 active, default style, and
    /// the current screen's saved cursor back to its default (home). The text, the cursor position, LNM, DECSCNM,
    /// tab stops and the scrollback are kept; so are the xterm extension modes (mouse 1000–1006, 1004, 1007, 2004,
    /// 2026) and the cursor style, which the VT510 table does not list.
    mutating func softReset() {
        modes.cursorVisible = true
        modes.insert = false
        modes.originMode = false
        modes.autowrap = false
        modes.applicationCursorKeys = false
        modes.applicationKeypad = false
        isWrapPending = false
        resetScrollRegion()
        charsets = TerminalCharsets()
        currentStyleID = TerminalCell.defaultStyleID
        savedCursor = nil
    }

    /// DECALN (`ESC # 8`): full margins, cursor home, every cell an `E` with the default style. Soft-wrap marks are
    /// cleared.
    mutating func screenAlignmentTest() {
        resetScrollRegion()
        moveTo(row: 0, column: 0)
        var row = TerminalRow(columns: columns)
        for column in 0 ..< columns {
            row.cells[column] = TerminalCell(scalar: Self.alignmentCharacter, width: .narrow)
        }
        grid = ContiguousArray(repeating: row, count: rows)
        noteCellWrites(rows * columns)
        markDirty(0 ... rows - 1)
    }
}
