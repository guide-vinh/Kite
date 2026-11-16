import Foundation

/// A `path:line` or `path:line:col` found in the text of the terminal (brief 49 P3, FR-TERM-26), or an agent tool
/// line or bare path (step 50 X4b, FR-TERM-55; `form`): the path exactly as printed (relative or absolute, not yet
/// resolved), the 1-based line and column, and the cells to underline.
public struct TerminalPathLocation: Sendable, Equatable {
    /// The path as printed, without the `:line[:col]`. Never logged.
    public let path: String
    /// 1-based line; 1 when none is printed (`printsLine` false).
    public let line: Int
    /// 1-based column, or `nil` when only a line is printed.
    public let column: Int?
    /// The cells of the path and its `:line[:col]`, one half-open range per line in reading order.
    public let cellRanges: [Range<TerminalTextPosition>]
    /// How it was printed; decides whether it must resolve inside the project (`requiresProjectFile`).
    public let form: TerminalPathLocationForm
    /// Whether a line was printed; false for a bare path and `Verb(path)`, which open at line 1.
    public let printsLine: Bool

    public init(
        path: String,
        line: Int,
        column: Int?,
        cellRanges: [Range<TerminalTextPosition>],
        form: TerminalPathLocationForm = .lineSuffix,
        printsLine: Bool = true
    ) {
        self.path = path
        self.line = line
        self.column = column
        self.cellRanges = cellRanges
        self.form = form
        self.printsLine = printsLine
    }

    /// The text as printed without the agent's verb, `path:line[:col]` or `path` (the hover tooltip).
    public var text: String {
        guard printsLine else {
            return path
        }
        return column.map { "\(path):\(line):\($0)" } ?? "\(path):\(line)"
    }
}
