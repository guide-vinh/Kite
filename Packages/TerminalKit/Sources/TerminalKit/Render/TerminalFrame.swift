import TerminalCore

/// What the view needs to draw after a batch of output (ADR 0031 D6): taken from `TerminalEngine.takeFrame()` on
/// the display link, then drawn without the engine lock.
struct TerminalFrame: Sendable, Equatable {
    let columns: Int
    let rows: Int
    let cursor: TerminalCursorPosition
    /// DECTCEM: the program shows the cursor.
    let isCursorVisible: Bool
    /// DECSCUSR shape and blinking (`TerminalEmulator.cursorStyle`).
    let cursorStyle: ScreenCursorStyle
    /// The cursor position, visibility or style differs from the previous frame.
    let cursorChanged: Bool
    /// DECSCNM (mode 5): default foreground and background are drawn swapped.
    let isReverseVideo: Bool
    let changes: TerminalScreenChanges
    /// The rows to redraw, in screen order: every row when `redrawsEverything`, else the dirty rows (after a scroll
    /// by `shiftedLines`, they include the rows it exposed at the bottom).
    let renderRows: [TerminalRenderRow]

    /// The whole grid must be redrawn: a full redraw, or a scroll by at least the screen's height.
    var redrawsEverything: Bool {
        changes.needsFullRedraw || changes.scrolledUp >= rows
    }

    /// Lines the whole screen scrolled up since the previous frame when the rows kept can be shifted up by that
    /// many (round B2); 0 when nothing scrolled or everything is redrawn anyway.
    var shiftedLines: Int {
        redrawsEverything ? 0 : changes.scrolledUp
    }

    /// Nothing to draw: no row changed, nothing scrolled and the cursor did not move.
    var isEmpty: Bool {
        renderRows.isEmpty && !redrawsEverything && shiftedLines == 0 && !cursorChanged
    }
}
