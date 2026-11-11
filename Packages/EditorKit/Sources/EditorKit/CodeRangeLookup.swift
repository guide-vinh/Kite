import Foundation

/// Answers "is this offset code?" (not inside a string or comment token) for one bracket match, tokenizing each line
/// it is asked about once (`SyntaxHighlighter.tokens(ofLine:)`).
@MainActor
final class CodeRangeLookup {
    private let lineIndex: LineIndex
    private let tokens: (Int) -> [SyntaxToken]
    private var cachedLines: [Int: [SyntaxToken]] = [:]

    init(lineIndex: LineIndex, tokens: @escaping (Int) -> [SyntaxToken]) {
        self.lineIndex = lineIndex
        self.tokens = tokens
    }

    func isCode(_ offset: Int) -> Bool {
        let line = lineIndex.line(containing: offset)
        let column = offset - lineIndex.lineStart(line)
        let lineTokens = cachedLines[line] ?? tokens(line)
        cachedLines[line] = lineTokens
        guard let token = lineTokens.first(where: { $0.range.contains(column) }) else {
            return true
        }
        return token.role != .string && token.role != .comment
    }
}
