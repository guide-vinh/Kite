/// Where a wheel or trackpad scroll goes (brief T11 B, TE-IN-07/08).
enum TerminalWheelRoute: Sendable, Equatable {
    /// Wheel button reports to the program (mouse reporting is active).
    case report
    /// Cursor up/down keys (alternate scroll, mode 1007).
    case alternateScroll
    /// The view's scrollback viewport (normal screen).
    case viewport
    /// Nothing: the alternate screen without 1007 and without reporting.
    case none
}
