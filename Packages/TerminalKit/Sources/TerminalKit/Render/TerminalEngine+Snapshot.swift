import TerminalCore

/// Copies of the engine's screen for the view's scrollback viewport, selection and copy (brief T11 B) and, later,
/// find (T12). Each takes the lock only to copy a `TerminalScreen` value (copy-on-write) or a few numbers; callers
/// drop the copy as soon as they have read it, so a feed on another thread rarely has to duplicate storage.
extension TerminalEngine {
    /// A copy of the screen as it is now.
    func snapshot() -> TerminalScreen {
        withState { $0.emulator.screen }
    }

    /// A reader over a copy of the screen as it is now.
    func reader() -> TerminalBufferReader {
        TerminalBufferReader(screen: snapshot())
    }

    /// The screen's line numbers now.
    func lineNumbers() -> TerminalLineNumbers {
        withState { TerminalLineNumbers(screen: $0.emulator.screen) }
    }

    /// `takeFrame()`, the line numbers of the same state and, when `withScreen` (the view has a selection), a copy of
    /// that same screen, under one lock: the selection check reads the text the frame shows, never a screen the
    /// feeding thread has moved on since (brief KE-A fix round 1). The caller drops the copy after the check.
    func takeFrame(withScreen: Bool) -> TerminalTakenFrame {
        withState { state in
            let frame = state.takeFrame()
            let screen = state.emulator.screen
            return TerminalTakenFrame(
                frame: frame, lines: TerminalLineNumbers(screen: screen), screen: withScreen ? screen : nil
            )
        }
    }
}
