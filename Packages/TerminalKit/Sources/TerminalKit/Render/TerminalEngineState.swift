import TerminalCore

/// Everything `TerminalEngine` guards with its lock: the emulator, the changes not yet taken as a frame, the cursor
/// the last frame reported, and the change hook.
struct TerminalEngineState: Sendable {
    var emulator: TerminalEmulator
    /// Changes taken from the emulator after each feed and merged until the next frame.
    var pending: TerminalScreenChanges
    /// The cursor as of the last frame (or the start): a feed that moves it is a change.
    var lastCursor: TerminalCursorPosition
    var lastCursorVisible: Bool
    var lastCursorStyle: ScreenCursorStyle
    var onChange: (@Sendable () -> Void)?

    /// The first frame redraws everything; the emulator's own "new screen" changes are taken now so the first feed
    /// reports only what it changed.
    init(emulator: TerminalEmulator) {
        var emulator = emulator
        pending = emulator.takeChanges()
        pending.needsFullRedraw = true
        lastCursor = emulator.screen.cursor
        lastCursorVisible = emulator.screen.modes.cursorVisible
        lastCursorStyle = emulator.cursorStyle
        self.emulator = emulator
    }

    /// Runs `body` on the emulator and moves its changes into `pending`; true when `body` changed something (rows,
    /// cursor position, visibility or style).
    mutating func update(_ body: (inout TerminalEmulator) -> Void) -> Bool {
        let cursorBefore = emulator.screen.cursor
        let visibleBefore = emulator.screen.modes.cursorVisible
        let styleBefore = emulator.cursorStyle
        body(&emulator)
        let changes = emulator.takeChanges()
        pending.merge(changes)
        let screen = emulator.screen
        return !changes.isEmpty || screen.cursor != cursorBefore || screen.modes.cursorVisible != visibleBefore
            || emulator.cursorStyle != styleBefore
    }

    /// The frame for everything since the previous one; clears `pending`.
    mutating func takeFrame() -> TerminalFrame {
        let changes = pending
        pending = TerminalScreenChanges()
        let screen = emulator.screen
        let cursorStyle = emulator.cursorStyle
        let cursorChanged = screen.cursor != lastCursor || screen.modes.cursorVisible != lastCursorVisible
            || cursorStyle != lastCursorStyle
        lastCursor = screen.cursor
        lastCursorVisible = screen.modes.cursorVisible
        lastCursorStyle = cursorStyle
        let indices: [Int] = changes.needsFullRedraw || changes.scrolledUp > 0
            ? Array(0 ..< screen.rows)
            : changes.dirtyRows.filter { $0 < screen.rows }
        return TerminalFrame(
            columns: screen.columns,
            rows: screen.rows,
            cursor: screen.cursor,
            isCursorVisible: screen.modes.cursorVisible,
            cursorStyle: cursorStyle,
            cursorChanged: cursorChanged,
            changes: changes,
            renderRows: indices.map(renderRow(at:))
        )
    }

    private func renderRow(at index: Int) -> TerminalRenderRow {
        let row = emulator.screen.row(at: index)
        var styles: [UInt32: TerminalStyle] = [:]
        for cell in row.cells where styles[cell.styleID] == nil {
            styles[cell.styleID] = emulator.style(of: cell)
        }
        return TerminalRenderRow(index: index, row: row, styles: styles)
    }
}
