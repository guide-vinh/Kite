import Foundation

/// A cursor position, 0-based.
public struct TerminalCursorPosition: Sendable, Equatable {
    public var row: Int
    public var column: Int

    public init(row: Int, column: Int) {
        self.row = row
        self.column = column
    }
}
