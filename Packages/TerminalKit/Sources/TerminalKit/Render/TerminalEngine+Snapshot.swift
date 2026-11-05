import TerminalCore

/// Copies of the engine's screen for the view's scrollback viewport, selection and copy (brief T11 B) and, later,
/// find (T12). Each takes the lock only to copy a `TerminalScreen` value (copy-on-write) or a few numbers; callers
/// drop the copy as soon as they have read it, so a feed on another thread rarely has to duplicate storage.
extension TerminalEngine {
    /// A copy of the screen as it is now.
    func snapshot() -> TerminalScreen {
        state.withLock { $0.emulator.screen }
    }

    /// A reader over a copy of the screen as it is now.
    func reader() -> TerminalBufferReader {
        TerminalBufferReader(screen: snapshot())
    }

    /// The screen's line numbers now.
    func lineNumbers() -> TerminalLineNumbers {
        state.withLock { TerminalLineNumbers(screen: $0.emulator.screen) }
    }

    /// `takeFrame()` and the line numbers of the same state, under one lock.
    func takeFrameAndLines() -> (frame: TerminalFrame, lines: TerminalLineNumbers) {
        state.withLock { state in
            let frame = state.takeFrame()
            return (frame, TerminalLineNumbers(screen: state.emulator.screen))
        }
    }
}
