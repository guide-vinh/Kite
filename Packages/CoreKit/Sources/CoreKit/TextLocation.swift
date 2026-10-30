/// A place in a text file to open the editor at.
public struct TextLocation: Sendable, Equatable, Hashable {
    /// 1-based line number.
    public let line: Int
    /// 1-based UTF-16 column.
    public let column: Int
    /// UTF-16 length of the range to select (0: just place the caret).
    public let length: Int

    public init(line: Int, column: Int, length: Int) {
        self.line = line
        self.column = column
        self.length = length
    }
}
