import Foundation

/// The button of a mouse event (brief T11 A4, TE-IN-07).
public enum MouseButton: Sendable, Equatable, CaseIterable {
    case left
    case middle
    case right
    /// No button: motion with no button held.
    case none
    case wheelUp
    case wheelDown
    case wheelLeft
    case wheelRight

    /// True for the three pressable buttons.
    public var isPressable: Bool {
        switch self {
        case .left, .middle, .right: true
        case .none, .wheelUp, .wheelDown, .wheelLeft, .wheelRight: false
        }
    }

    /// True for the four wheel directions.
    public var isWheel: Bool {
        switch self {
        case .wheelUp, .wheelDown, .wheelLeft, .wheelRight: true
        case .left, .middle, .right, .none: false
        }
    }
}
