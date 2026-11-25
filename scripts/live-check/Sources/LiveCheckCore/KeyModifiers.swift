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
    /// The fn flag a real keyboard sets on PgUp / PgDn / Home / End (not shown in `symbols`, as menus do not show it).
    public static let function = KeyModifiers(rawValue: 1 << 4)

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
