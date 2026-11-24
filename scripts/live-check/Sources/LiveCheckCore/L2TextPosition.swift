import Foundation

/// A 1-based line and column in a text, from a UTF-16 offset (the editor's `AXSelectedTextRange` location). The editor
/// opens a problem at its 1-based line and column counted in characters (`WorkspaceViewModel.open(url:line:column:)`);
/// the fixture text is ASCII, so characters and UTF-16 units agree.
public struct L2TextPosition: Sendable, Equatable, CustomStringConvertible {
    public let line: Int
    public let column: Int

    public init(line: Int, column: Int) {
        self.line = line
        self.column = column
    }

    /// `nil` when `offset` lies outside the text.
    public init?(offset: Int, in text: String) {
        let units = Array(text.utf16)
        guard offset >= 0, offset <= units.count else { return nil }
        let newline = UInt16(UInt8(ascii: "\n"))
        var line = 1
        var lineStart = 0
        for index in 0 ..< offset where units[index] == newline {
            line += 1
            lineStart = index + 1
        }
        self.init(line: line, column: offset - lineStart + 1)
    }

    public var description: String {
        "\(line):\(column)"
    }
}
