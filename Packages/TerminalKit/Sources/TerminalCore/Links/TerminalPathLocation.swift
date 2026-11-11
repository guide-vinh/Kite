import Foundation

/// A `path:line` or `path:line:col` found in the text of the terminal (brief 49 P3, FR-TERM-26): the path exactly
/// as printed (relative or absolute, not yet resolved), the 1-based line and column, and the cells to underline.
public struct TerminalPathLocation: Sendable, Equatable {
    /// The path as printed, without the `:line[:col]`. Never logged.
    public let path: String
    /// 1-based line.
    public let line: Int
    /// 1-based column, or `nil` when only a line is printed.
    public let column: Int?
    /// The cells of the path and its `:line[:col]`, one half-open range per line in reading order.
    public let cellRanges: [Range<TerminalTextPosition>]

    public init(path: String, line: Int, column: Int?, cellRanges: [Range<TerminalTextPosition>]) {
        self.path = path
        self.line = line
        self.column = column
        self.cellRanges = cellRanges
    }

    /// The text as printed, `path:line[:col]` (the hover tooltip).
    public var text: String {
        column.map { "\(path):\(line):\($0)" } ?? "\(path):\(line)"
    }
}
