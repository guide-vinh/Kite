import TerminalCore

/// Where and how the renderer draws the cursor in one pass; nil (no cursor) when DECTCEM is off or the blink is in
/// its "off" half.
struct TerminalCursorDrawState: Sendable, Equatable {
    let position: TerminalCursorPosition
    let shape: ScreenCursorShape
    /// The view has no focus (window not key, or another view is first responder): an outline of the cell instead of
    /// the shape.
    let isHollow: Bool
}
