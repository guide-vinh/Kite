import Foundation

/// One mouse event on the grid, independent of AppKit (brief T11 A4, TE-IN-07).
///
/// `button` depends on `kind`: for `.press` and `.release`, the button pressed or released (left, middle, right);
/// for `.wheel`, the direction (`.wheelUp` … `.wheelRight`); for `.motion`, the button held while moving (left,
/// middle or right), or `.none` when no button is held.
public struct MouseEvent: Sendable, Equatable {
    public var kind: MouseEventKind
    public var button: MouseButton
    /// 0-based cell column.
    public var column: Int
    /// 0-based cell row on the screen.
    public var row: Int
    public var modifiers: MouseModifiers

    public init(kind: MouseEventKind, button: MouseButton, column: Int, row: Int, modifiers: MouseModifiers = []) {
        self.kind = kind
        self.button = button
        self.column = column
        self.row = row
        self.modifiers = modifiers
    }
}
