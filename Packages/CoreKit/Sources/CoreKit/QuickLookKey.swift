/// A key typed while the Quick Look panel is the key window that belongs to the source it follows (Finder's model).
public enum QuickLookKey: Equatable, Sendable {
    /// ↑: the row above.
    case previous
    /// ↓: the row below.
    case next
    /// Space: closes the panel.
    case toggle
}
