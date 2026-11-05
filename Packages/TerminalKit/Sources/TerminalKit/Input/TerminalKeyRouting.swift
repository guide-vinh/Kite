import TerminalCore

/// Decides whether a key bypasses the input context (ADR 0031 D7). Keys the input method never composes are encoded
/// and sent at once; text keys, Backspace, Return, Tab, the numeric keypad and the composing Option side go through
/// `interpretKeyEvents`, so OpenKey's synthetic Backspace + replacement events, Telex and dead keys arrive as in an
/// AppKit text view.
enum TerminalKeyRouting {
    /// True when `event` is encoded with `KeyEncoder` and sent directly.
    static func sendsDirectly(_ event: KeyEvent, options: KeyEncodingOptions) -> Bool {
        if event.modifiers.contains(.control) || isMetaHeld(event.modifiers, setting: options.optionAsMeta) {
            return true
        }
        switch event.key {
        case .up, .down, .left, .right, .home, .end, .pageUp, .pageDown, .insert, .forwardDelete, .function, .escape:
            return true
        case .keypad:
            return options.applicationKeypad
        case .backspace, .tab, .enter, .character:
            return false
        }
    }

    /// True when an Option side held in `modifiers` is Meta under `setting` (Q3: left = Meta by default).
    static func isMetaHeld(_ modifiers: KeyModifiers, setting: OptionAsMeta) -> Bool {
        switch setting {
        case .off: false
        case .left: modifiers.contains(.leftOption)
        case .right: modifiers.contains(.rightOption)
        case .both: modifiers.hasOption
        }
    }
}
