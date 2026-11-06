import TerminalCore

/// Everything `TerminalEngine` guards with its lock: the emulator, the changes not yet taken as a frame, the cursor
/// the last frame reported, the host changes not yet taken, and the change hook.
struct TerminalEngineState: Sendable {
    var emulator: TerminalEmulator
    /// Changes taken from the emulator after each feed and merged until the next frame.
    var pending: TerminalScreenChanges
    /// Host changes taken from the emulator after each feed and merged until the host takes them.
    var pendingHost = TerminalHostChanges()
    /// The cursor as of the last frame (or the start): a feed that moves it is a change.
    var lastCursor: TerminalCursorPosition
    var lastCursorVisible: Bool
    var lastCursorStyle: ScreenCursorStyle
    var onChange: (@Sendable () -> Void)?
    /// Lock holds of `feed` and the most bytes and work one of them parsed (tests; brief T18 fix round 1).
    var feedStats = TerminalFeedStats()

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

    /// Runs `body` on the emulator and moves its changes into `pending` and `pendingHost`; true when `body` changed
    /// something (rows, cursor position, visibility or style, DECSCNM, or a host change). A DECSCNM change redraws
    /// everything.
    mutating func update(_ body: (inout TerminalEmulator) -> Void) -> Bool {
        let cursorBefore = emulator.screen.cursor
        let visibleBefore = emulator.screen.modes.cursorVisible
        let styleBefore = emulator.cursorStyle
        let reverseBefore = emulator.screen.modes.reverseVideo
        body(&emulator)
        let changes = emulator.takeChanges()
        pending.merge(changes)
        let hostChanges = emulator.takeHostChanges()
        pendingHost.merge(hostChanges)
        let screen = emulator.screen
        let reverseChanged = screen.modes.reverseVideo != reverseBefore
        if reverseChanged {
            pending.needsFullRedraw = true
        }
        return !changes.isEmpty || screen.cursor != cursorBefore || screen.modes.cursorVisible != visibleBefore
            || emulator.cursorStyle != styleBefore || reverseChanged || hostChanges != TerminalHostChanges()
    }

    /// Parses the start of `slice` within `workBudget` (one lock hold of `TerminalEngine.feed`); returns how many
    /// bytes it parsed (at least one of a non-empty slice) and the change hook to call when something changed.
    mutating func feedHold(
        _ slice: ArraySlice<UInt8>,
        workBudget: Int
    ) -> (parsed: Int, hook: (@Sendable () -> Void)?) {
        var parsed = 0
        let changed = update { emulator in
            parsed = slice.withUnsafeBufferPointer { emulator.feed($0, workBudget: workBudget) }
        }
        feedStats.note(bytes: parsed, work: emulator.lastFeedWork)
        return (parsed, changed ? onChange : nil)
    }

    /// The host changes since the last take; clears them.
    mutating func takeHostChanges() -> TerminalHostChanges {
        defer { pendingHost = TerminalHostChanges() }
        return pendingHost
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
        // A scroll of fewer lines than the screen sends only the dirty rows (they include the rows it exposed): the
        // view shifts the rows it has (round B2).
        let indices: [Int] = changes.needsFullRedraw || changes.scrolledUp >= screen.rows
            ? Array(0 ..< screen.rows)
            : changes.dirtyRows.filter { $0 < screen.rows }
        return TerminalFrame(
            columns: screen.columns,
            rows: screen.rows,
            cursor: screen.cursor,
            isCursorVisible: screen.modes.cursorVisible,
            cursorStyle: cursorStyle,
            cursorChanged: cursorChanged,
            isReverseVideo: screen.modes.reverseVideo,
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
