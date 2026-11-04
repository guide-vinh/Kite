import Foundation

/// The on/off attributes of a style (SGR 1, 2, 3, 5/6, 7, 8, 9, 53), one bit each.
public struct TerminalStyleAttributes: OptionSet, Sendable, Hashable {
    public let rawValue: UInt8

    public init(rawValue: UInt8) {
        self.rawValue = rawValue
    }

    public static let bold = TerminalStyleAttributes(rawValue: 1 << 0)
    public static let dim = TerminalStyleAttributes(rawValue: 1 << 1)
    public static let italic = TerminalStyleAttributes(rawValue: 1 << 2)
    /// SGR 5 and 6; drawn steady, not blinking (ADR 0031 D5).
    public static let blink = TerminalStyleAttributes(rawValue: 1 << 3)
    public static let inverse = TerminalStyleAttributes(rawValue: 1 << 4)
    public static let hidden = TerminalStyleAttributes(rawValue: 1 << 5)
    public static let strikethrough = TerminalStyleAttributes(rawValue: 1 << 6)
    public static let overline = TerminalStyleAttributes(rawValue: 1 << 7)
}
