import os
import TerminalCore

/// The lock-guarded terminal state of the own renderer (ADR 0031 D1/D6): a `TerminalEmulator` fed from any thread,
/// and frames taken by the view on the display link. The lock is held only to parse and to copy rows, never to draw.
/// Every call but `feed` goes ahead of a feeding thread waiting for the lock (`TerminalEngineGate`).
final class TerminalEngine: Sendable {
    private let state: OSAllocatedUnfairLock<TerminalEngineState>
    private let gate = TerminalEngineGate()

    init(
        columns: Int,
        rows: Int,
        scrollbackLines: Int = TerminalDefaults.scrollbackLines,
        configuration: TerminalEmulatorConfiguration = TerminalEmulatorConfiguration()
    ) {
        let emulator = TerminalEmulator(
            columns: columns, rows: rows, scrollbackLines: scrollbackLines, configuration: configuration
        )
        state = OSAllocatedUnfairLock(initialState: TerminalEngineState(emulator: emulator))
    }

    /// Runs `body` under the engine lock, ahead of any feeder waiting for it.
    func withState<Result: Sendable>(_ body: @Sendable (inout TerminalEngineState) -> Result) -> Result {
        gate.prioritized {
            state.withLock(body)
        }
    }

    /// Sets the hook called (on the feeding thread, outside the lock) after a feed or resize that changed something:
    /// the screen, the cursor, DECSCNM, or what the host shows (title, working directory, bell). Set it once, before
    /// output starts.
    func setOnChange(_ handler: @escaping @Sendable () -> Void) {
        withState { $0.onChange = handler }
    }

    /// Parses `bytes` into the screen. Callable from any thread.
    ///
    /// The bytes are parsed in lock holds of at most `PTYLimits.parseSlice` bytes and `TerminalLimits.maxFeedWork`
    /// cells of work each (ADR 0031 D2, brief T18 fix round 1), so the main thread never waits for more than one
    /// hold. Before each hold it waits while another call is waiting for the lock, so a stream of output never keeps
    /// the view from taking a frame. The result is the same as one parse of all the bytes.
    func feed(_ bytes: [UInt8]) {
        var start = bytes.startIndex
        while start < bytes.endIndex {
            let slice = bytes[start ..< min(start + PTYLimits.parseSlice, bytes.endIndex)]
            gate.yieldToPrioritizedCallers()
            let (parsed, hook) = state.withLock { state in
                state.feedHold(slice, workBudget: TerminalLimits.maxFeedWork)
            }
            hook?()
            start += parsed
        }
    }

    /// Resizes the screen (no reflow, see `TerminalEmulator.resize`).
    func resize(columns: Int, rows: Int) {
        let hook: (@Sendable () -> Void)? = withState { state in
            state.update { $0.resize(columns: columns, rows: rows) } ? state.onChange : nil
        }
        hook?()
    }

    /// Sets the scrollback length while the session runs (a Settings change, brief KE-C item 3): a lower length drops
    /// the oldest lines now and the change hook runs, so the view takes a frame; a higher one keeps every line.
    func setScrollbackLines(_ lines: Int) {
        let hook: (@Sendable () -> Void)? = withState { state in
            state.update { $0.setScrollbackLines(lines) } ? state.onChange : nil
        }
        hook?()
    }

    /// The scrollback line cap now (tests).
    var scrollbackLineCap: Int {
        withState { $0.emulator.screen.scrollbackLineCap }
    }

    /// Everything that changed since the previous frame, with copies of the rows to redraw.
    func takeFrame() -> TerminalFrame {
        withState { $0.takeFrame() }
    }

    /// The answers to queries (DA, DSR, DECRQM, OSC colour reports …) to write to the PTY, in order; empties them.
    func takeReplies() -> [UInt8] {
        withState { $0.emulator.takeReplies() }
    }

    /// What changed for the host (title, OSC 7 directory, bells, an allowed clipboard write) since the last take,
    /// merged over every feed in between; resets it.
    func takeHostChanges() -> TerminalHostChanges {
        withState { $0.takeHostChanges() }
    }

    /// The window title (sanitized by TerminalCore); empty when no program set one.
    var title: String {
        withState { $0.emulator.title }
    }

    /// The OSC 7 working directory (an absolute path, never opened here), or `nil`.
    var workingDirectory: String? {
        withState { $0.emulator.workingDirectory }
    }

    /// Sets the colours OSC 10/11/12 queries are answered with (they follow the theme).
    func setReportColors(_ colors: TerminalReportColors) {
        withState { $0.emulator.configuration.reportColors = colors }
    }

    /// Sets the user's cursor style (Settings), which DECSCUSR 0 returns to; a cursor still in the old default takes
    /// it at once (`TerminalScreen.updateConfiguration`), and the next frame draws it.
    func setDefaultCursorStyle(_ style: ScreenCursorStyle) {
        let hook: (@Sendable () -> Void)? = withState { state in
            state.update { $0.configuration.defaultCursorStyle = style } ? state.onChange : nil
        }
        hook?()
    }

    /// A copy of the emulator's modes (input encoding reads DECCKM, keypad, LNM, 1004 and 2004 per keystroke).
    var modes: TerminalModes {
        withState { $0.emulator.screen.modes }
    }

    /// The current grid size.
    var gridSize: (columns: Int, rows: Int) {
        withState { ($0.emulator.screen.columns, $0.emulator.screen.rows) }
    }

    /// Lines in the scrollback.
    var scrollbackCount: Int {
        withState { $0.emulator.scrollbackCount }
    }

    /// The prompts the shell marked (OSC 133) on the normal screen and its scrollback, oldest first, in absolute line
    /// numbers (brief 49 Peer 1; `TerminalScreen.shellPromptRecords()`).
    func shellPromptRecords() -> [TerminalPromptRecord] {
        withState { $0.emulator.screen.shellPromptRecords() }
    }
}
