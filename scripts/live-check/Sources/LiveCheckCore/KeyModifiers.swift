import Foundation

/// Modifier keys of a posted key event; the executable maps them to `CGEventFlags`.
public struct KeyModifiers: OptionSet, Sendable, Hashable {
    public let rawValue: UInt8

    public init(rawValue: UInt8) {
        self.rawValue = rawValue
    }

    public static let command = KeyModifiers(rawValue: 1 << 0)
    public static let shift = KeyModifiers(rawValue: 1 << 1)
    public static let option = KeyModifiers(rawValue: 1 << 2)
    public static let control = KeyModifiers(rawValue: 1 << 3)

    /// `⌃⌥⇧⌘` order, as macOS menus show them.
    public var symbols: String {
        var text = ""
        if contains(.control) {
            text += "⌃"
        }
        if contains(.option) {
            text += "⌥"
        }
        if contains(.shift) {
            text += "⇧"
        }
        if contains(.command) {
            text += "⌘"
        }
        return text
    }
}
