import Foundation

/// A key on the numeric keypad.
public enum KeypadKey: Sendable, Equatable, Hashable, CaseIterable {
    case digit0, digit1, digit2, digit3, digit4, digit5, digit6, digit7, digit8, digit9
    case decimal, enter, plus, minus, multiply, divide, equals
}
