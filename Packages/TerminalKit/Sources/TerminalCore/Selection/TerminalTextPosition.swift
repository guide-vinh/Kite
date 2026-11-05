import Foundation

/// A place in the buffer by absolute line number (`TerminalScreen.firstLineNumber`) and 0-based column (brief T11
/// A6). Ordered by line, then column.
public struct TerminalTextPosition: Sendable, Hashable, Comparable {
    public var line: Int
    public var column: Int

    public init(line: Int, column: Int) {
        self.line = line
        self.column = column
    }

    public static func < (lhs: TerminalTextPosition, rhs: TerminalTextPosition) -> Bool {
        (lhs.line, lhs.column) < (rhs.line, rhs.column)
    }
}
