import os
import TerminalCore

/// The lock-guarded terminal state of the own renderer (ADR 0031 D1/D6): a `TerminalEmulator` fed from any thread,
/// and frames taken by the view on the display link. The lock is held only to parse and to copy rows, never to draw.
final class TerminalEngine: Sendable {
    private let state: OSAllocatedUnfairLock<TerminalEngineState>

    init(columns: Int, rows: Int, scrollbackLines: Int = TerminalDefaults.scrollbackLines) {
        let emulator = TerminalEmulator(columns: columns, rows: rows, scrollbackLines: scrollbackLines)
        state = OSAllocatedUnfairLock(initialState: TerminalEngineState(emulator: emulator))
    }

    /// Sets the hook called (on the feeding thread, outside the lock) after a feed or resize that changed something.
    /// Set it once, before output starts.
    func setOnChange(_ handler: @escaping @Sendable () -> Void) {
        state.withLock { $0.onChange = handler }
    }

    /// Parses `bytes` into the screen. Callable from any thread.
    func feed(_ bytes: [UInt8]) {
        let hook: (@Sendable () -> Void)? = state.withLock { state in
            state.update { $0.feed(bytes) } ? state.onChange : nil
        }
        hook?()
    }

    /// Resizes the screen (no reflow, see `TerminalEmulator.resize`).
    func resize(columns: Int, rows: Int) {
        let hook: (@Sendable () -> Void)? = state.withLock { state in
            state.update { $0.resize(columns: columns, rows: rows) } ? state.onChange : nil
        }
        hook?()
    }

    /// Everything that changed since the previous frame, with copies of the rows to redraw.
    func takeFrame() -> TerminalFrame {
        state.withLock { $0.takeFrame() }
    }

    /// A copy of the emulator's modes (input encoding reads DECCKM, keypad, LNM, 1004 and 2004 per keystroke).
    var modes: TerminalModes {
        state.withLock { $0.emulator.screen.modes }
    }

    /// The current grid size.
    var gridSize: (columns: Int, rows: Int) {
        state.withLock { ($0.emulator.screen.columns, $0.emulator.screen.rows) }
    }
}
