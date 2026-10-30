/// One matching line of Find in Files.
public struct ContentSearchMatch: Sendable, Equatable, Hashable {
    /// Path relative to the searched root, components separated by `/`.
    public let relativePath: String
    /// 1-based line number.
    public let line: Int
    /// 1-based UTF-16 column of the first match on the line (where a click puts the selection).
    public let column: Int
    /// The line without its line terminator (`\n` or `\r\n`).
    public let lineText: String
    /// Every match on the line as UTF-16 offset ranges into `lineText`, ascending. Empty only when git reported a
    /// column outside the line (then `column` is 1).
    public let matchRanges: [Range<Int>]

    public init(relativePath: String, line: Int, column: Int, lineText: String, matchRanges: [Range<Int>]) {
        self.relativePath = relativePath
        self.line = line
        self.column = column
        self.lineText = lineText
        self.matchRanges = matchRanges
    }
}
