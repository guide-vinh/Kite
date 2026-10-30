/// JSON (and JSON with comments, e.g. `tsconfig.json`).
///
/// Role mapping: object keys → `type`; string values → `string`; `true`/`false`/`null` → `keyword`; numbers →
/// `number`; `{}[]:,` → `punctuation`; `//` and `/* */` → `comment`.
struct JSONTokenizer: SyntaxTokenizer {
    private static let lineComment = Array("//".utf16)
    private static let blockOpen = Array("/*".utf16)
    private static let blockClose = Array("*/".utf16)
    private static let literals: Set<[UInt16]> = Set(["true", "false", "null"].map { Array($0.utf16) })
    private static let structural: Set<UInt16> = Set("{}[]:,".utf16)

    func tokenize(line: String, startState: LineState) -> SyntaxLineResult {
        var scanner = LineScanner(line)
        var state = LineState.normal
        if case let .blockComment(depth) = startState {
            state = scanner.scanBlockComment(
                from: 0, depth: depth, open: Self.blockOpen, close: Self.blockClose, nested: false
            )
        }
        while state == .normal, !scanner.isAtEnd {
            state = scanToken(&scanner)
        }
        return SyntaxLineResult(tokens: scanner.tokens, endState: state)
    }

    private func scanToken(_ scanner: inout LineScanner) -> LineState {
        guard let unit = scanner.current else {
            return .normal
        }
        let start = scanner.position
        if scanner.hasPrefix(Self.blockOpen) {
            scanner.advance(by: Self.blockOpen.count)
            return scanner.scanBlockComment(
                from: start, depth: 1, open: Self.blockOpen, close: Self.blockClose, nested: false
            )
        }
        if scanner.hasPrefix(Self.lineComment) {
            scanner.advanceToEnd()
            scanner.emit(from: start, role: .comment)
        } else if unit == CodeUnit.quote {
            scanner.advance()
            _ = scanner.scan(through: [CodeUnit.quote], allowsEscapes: true)
            let isKey = scanner.nextNonWhitespace() == CodeUnit.colon
            scanner.emit(from: start, role: isKey ? .type : .string)
        } else if CodeUnit.isDigit(unit) || (unit == CodeUnit.minus && scanner.peek(1).map(CodeUnit.isDigit) == true) {
            scanner.advance(by: unit == CodeUnit.minus ? 1 : 0)
            scanner.scanNumber()
            scanner.emit(from: start, role: .number)
        } else if CodeUnit.isLetter(unit) {
            scanner.advance(while: CodeUnit.isIdentifierPart)
            if Self.literals.contains(Array(scanner.units[start ..< scanner.position])) {
                scanner.emit(from: start, role: .keyword)
            }
        } else {
            scanner.advance()
            if Self.structural.contains(unit) {
                scanner.emit(from: start, role: .punctuation)
            }
        }
        return .normal
    }
}
