import Foundation

/// How a cell takes part in a character's width (ADR 0031 D4).
public enum TerminalCellWidth: UInt8, Sendable {
    /// The right half of a wide character; it draws nothing itself.
    case wideTail = 0
    /// A one-column character (or a blank).
    case narrow = 1
    /// The left half of a wide character; the next cell is its tail.
    case wideHead = 2
}
