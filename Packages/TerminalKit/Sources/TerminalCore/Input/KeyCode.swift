import Foundation

/// A platform-neutral key, as the input view maps it from the platform event (ADR 0031 D7).
public enum KeyCode: Sendable, Equatable, Hashable {
    case up, down, left, right
    case home, end, pageUp, pageDown, insert, forwardDelete
    case backspace, tab, enter, escape
    /// F1…F20; any other number encodes to nothing.
    case function(Int)
    case keypad(KeypadKey)
    /// A key that produces text (letters, digits, punctuation, space). The value is the base character: Shift
    /// applied, Option and Control not applied.
    case character(Character)
}
