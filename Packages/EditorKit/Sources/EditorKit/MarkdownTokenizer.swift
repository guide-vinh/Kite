/// Markdown (CommonMark subset), block level. Inline spans are handled by `MarkdownInlineScanner`.
///
/// Role mapping: headings → `keyword`; fenced code body and inline code → `string`; fences → `punctuation` (the
/// info string, e.g. `swift`, → `keyword`); block quotes and `<!-- -->` → `comment`; list bullets →
/// `punctuation`; ordered list numbers → `number`; emphasis/strong → `type`; link text → `function`, link
/// destination → `string`, link brackets → `punctuation`.
struct MarkdownTokenizer: SyntaxTokenizer {
    /// CommonMark: up to 3 spaces of indentation keep a line a block marker.
    private static let maxMarkerIndent = 3
    private static let minFenceLength = 3
    private static let maxHeadingLevel = 6
    private static let fenceUnits: Set<UInt16> = [CodeUnit.backtick, CodeUnit.tilde]
    private static let bulletUnits: Set<UInt16> = [CodeUnit.minus, CodeUnit.star, CodeUnit.plus]
    private static let orderedListDelimiters: Set<UInt16> = [CodeUnit.dot, CodeUnit.closeParen]

    func tokenize(line: String, startState: LineState) -> SyntaxLineResult {
        var scanner = LineScanner(line)
        if case let .fencedCode(fence) = startState {
            return continueFence(Array(fence.utf16), scanner: &scanner)
        }
        guard skipIndent(&scanner) else {
            return SyntaxLineResult(tokens: [], endState: .normal)
        }
        if let fence = scanFenceOpener(&scanner) {
            return SyntaxLineResult(tokens: scanner.tokens, endState: .fencedCode(fence: fence))
        }
        if scanHeading(&scanner) || scanBlockQuote(&scanner) {
            return SyntaxLineResult(tokens: scanner.tokens, endState: .normal)
        }
        scanListMarker(&scanner)
        var inline = MarkdownInlineScanner(scanner: scanner)
        inline.scanToEnd()
        return SyntaxLineResult(tokens: inline.scanner.tokens, endState: .normal)
    }

    /// Skips up to `maxMarkerIndent` spaces; `false` for an indented code line (left plain).
    private func skipIndent(_ scanner: inout LineScanner) -> Bool {
        var count = 0
        while scanner.current == CodeUnit.space, count <= Self.maxMarkerIndent {
            scanner.advance()
            count += 1
        }
        return count <= Self.maxMarkerIndent
    }

    private func fenceRun(in scanner: LineScanner) -> [UInt16]? {
        guard let unit = scanner.current, Self.fenceUnits.contains(unit) else {
            return nil
        }
        var length = 0
        while scanner.peek(length) == unit {
            length += 1
        }
        return length >= Self.minFenceLength ? Array(repeating: unit, count: length) : nil
    }

    private func scanFenceOpener(_ scanner: inout LineScanner) -> String? {
        guard let run = fenceRun(in: scanner) else {
            return nil
        }
        let start = scanner.position
        scanner.advance(by: run.count)
        scanner.emit(from: start, role: .punctuation)
        scanner.skipWhitespace()
        let infoStart = scanner.position
        scanner.advanceToEnd()
        scanner.emit(from: infoStart, role: .keyword)
        return String(decoding: run, as: UTF16.self)
    }

    /// Inside a fence: a closing fence (same unit, at least as long, nothing after) ends it; any other line is code.
    private func continueFence(_ fence: [UInt16], scanner: inout LineScanner) -> SyntaxLineResult {
        let state = LineState.fencedCode(fence: String(decoding: fence, as: UTF16.self))
        guard skipIndent(&scanner), let run = fenceRun(in: scanner), run.first == fence.first,
              run.count >= fence.count
        else {
            scanner.advanceToEnd()
            scanner.emit(from: 0, role: .string)
            return SyntaxLineResult(tokens: scanner.tokens, endState: state)
        }
        let start = scanner.position
        scanner.advance(by: run.count)
        scanner.skipWhitespace()
        guard scanner.isAtEnd else {
            scanner.advanceToEnd()
            scanner.emit(from: 0, role: .string)
            return SyntaxLineResult(tokens: scanner.tokens, endState: state)
        }
        scanner.emit(range: start ..< start + run.count, role: .punctuation)
        return SyntaxLineResult(tokens: scanner.tokens, endState: .normal)
    }

    /// `#` … `######` followed by a space or the line end: the whole line is a heading.
    private func scanHeading(_ scanner: inout LineScanner) -> Bool {
        var level = 0
        while scanner.peek(level) == CodeUnit.hash {
            level += 1
        }
        let next = scanner.peek(level)
        guard level > 0, level <= Self.maxHeadingLevel, next.map(CodeUnit.isWhitespace) ?? true else {
            return false
        }
        let start = scanner.position
        scanner.advanceToEnd()
        scanner.emit(from: start, role: .keyword)
        return true
    }

    private func scanBlockQuote(_ scanner: inout LineScanner) -> Bool {
        guard scanner.current == CodeUnit.greaterThan else {
            return false
        }
        let start = scanner.position
        scanner.advanceToEnd()
        scanner.emit(from: start, role: .comment)
        return true
    }

    /// `- `, `* `, `+ ` → punctuation; `12. ` / `12) ` → number + punctuation.
    private func scanListMarker(_ scanner: inout LineScanner) {
        let start = scanner.position
        if let unit = scanner.current, Self.bulletUnits.contains(unit),
           scanner.peek(1).map(CodeUnit.isWhitespace) ?? true
        {
            scanner.advance()
            scanner.emit(from: start, role: .punctuation)
            return
        }
        var digits = 0
        while let unit = scanner.peek(digits), CodeUnit.isDigit(unit) {
            digits += 1
        }
        guard digits > 0, let delimiter = scanner.peek(digits), Self.orderedListDelimiters.contains(delimiter),
              scanner.peek(digits + 1).map(CodeUnit.isWhitespace) ?? true
        else {
            return
        }
        scanner.advance(by: digits)
        scanner.emit(from: start, role: .number)
        scanner.advance()
        scanner.emit(from: start + digits, role: .punctuation)
    }
}
