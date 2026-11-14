/// The cursor shape the user picks in Settings → Terminal → Cursor. A program's own DECSCUSR wins until it resets
/// (`CSI 0 SP q`), which returns to this shape.
public enum TerminalCursorShape: String, Codable, Sendable, Equatable, CaseIterable {
    case block
    case bar
    case underline
}
