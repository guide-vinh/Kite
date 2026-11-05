import TerminalCore

/// IME marked text as the renderer draws it (TE-REN-10, ADR 0031 D6): the uncommitted text, starting at the cursor
/// cell. It is drawn over the cells it covers and never enters the emulator's rows.
struct TerminalMarkedTextDrawState: Sendable, Equatable {
    let text: String
    let position: TerminalCursorPosition
}
