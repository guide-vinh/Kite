import Foundation

/// One key press (down and up) with modifiers, e.g. `KeyStroke(.t, [.command, .shift])` for ⇧⌘T.
public struct KeyStroke: Sendable, Hashable, CustomStringConvertible {
    public let key: KeyCode
    public let modifiers: KeyModifiers

    public init(_ key: KeyCode, _ modifiers: KeyModifiers = []) {
        self.key = key
        self.modifiers = modifiers
    }

    public var description: String {
        "\(modifiers.symbols)\(key)"
    }
}
