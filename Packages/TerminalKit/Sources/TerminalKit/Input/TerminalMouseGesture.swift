import TerminalCore

/// What a pressed mouse button is doing (brief T11 B), decided on the press and kept until its release. T12 adds a
/// link case, decided before these two.
enum TerminalMouseGesture: Sendable, Equatable {
    /// Events go to the program; the button pressed.
    case reporting(MouseButton)
    /// The left button selects text.
    case selecting
}
