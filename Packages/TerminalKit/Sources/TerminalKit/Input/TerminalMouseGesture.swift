import TerminalCore

/// What a pressed mouse button is doing (brief T11 B, T12 B2), decided on the press and kept until its release. The
/// link case is decided first, then reporting, then selection.
enum TerminalMouseGesture: Sendable, Equatable {
    /// A ⌘-press over a link: it opens on the release over the same cell (`pressed`); nothing is reported or
    /// selected.
    case link(TerminalLinkTarget, pressed: TerminalTextPosition)
    /// A plain press on a found image or folder path while the program reports the mouse: it opens on the release over
    /// the same cell and nothing is reported; a drag off the cell becomes `.reporting`, from `cell`.
    case path(TerminalLinkTarget, pressed: TerminalTextPosition, cell: TerminalCursorPosition)
    /// Events go to the program; the button pressed.
    case reporting(MouseButton)
    /// The left button selects text.
    case selecting
}
