import Foundation

/// What a mouse event did (brief T11 A4, TE-IN-07).
public enum MouseEventKind: Sendable, Equatable {
    /// A button went down.
    case press
    /// A button went up.
    case release
    /// The pointer moved to another cell.
    case motion
    /// One wheel step (one line); the direction is the event's button.
    case wheel
}
