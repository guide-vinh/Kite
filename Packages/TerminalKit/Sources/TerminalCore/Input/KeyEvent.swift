import Foundation

/// One key press, independent of AppKit.
public struct KeyEvent: Sendable, Equatable {
    public var key: KeyCode
    public var modifiers: KeyModifiers
    /// What the layout produced with every modifier applied (AppKit `characters`): composed Option text,
    /// IME output. nil for non-text keys.
    public var text: String?

    /// For `.character`, the `Character` inside is the base key: Shift applied, Option and Control NOT applied
    /// (used for Control and Meta).
    public init(key: KeyCode, modifiers: KeyModifiers = [], text: String? = nil) {
        self.key = key
        self.modifiers = modifiers
        self.text = text
    }
}
