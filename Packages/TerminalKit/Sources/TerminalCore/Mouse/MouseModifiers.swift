import Foundation

/// The modifier keys a mouse report carries (xterm `ctlseqs` "Mouse Tracking"): Shift, Meta (either Option) and
/// Control. ⌘ is never reported.
public struct MouseModifiers: OptionSet, Sendable, Hashable {
    public let rawValue: UInt8

    public init(rawValue: UInt8) {
        self.rawValue = rawValue
    }

    public static let shift = MouseModifiers(rawValue: 1 << 0)
    /// Either Option key.
    public static let meta = MouseModifiers(rawValue: 1 << 1)
    public static let control = MouseModifiers(rawValue: 1 << 2)
}
