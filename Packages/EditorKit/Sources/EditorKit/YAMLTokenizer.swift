/// YAML, line by line (block scalars `|`/`>` are not tracked across lines; their lines read as plain scalars).
///
/// Role mapping: mapping keys → `type`; quoted scalars → `string`; `true/false/null/yes/no/on/off/~` →
/// `keyword`; numeric scalars → `number`; `&anchor`/`*alias` → `function`; `#` comments → `comment`;
/// `- `, `:`, `---` and flow indicators → `punctuation`.
struct YAMLTokenizer: SyntaxTokenizer {
    private static let documentMarkers: [[UInt16]] = [Array("---".utf16), Array("...".utf16)]
    private static let literals: Set<String> = ["true", "false", "null", "yes", "no", "on", "off", "~"]
    private static let flowIndicators: Set<UInt16> = Set("[]{},".utf16)
    private static let anchorPrefixes: Set<UInt16> = [CodeUnit.unit("&"), CodeUnit.star]

    func tokenize(line: String, startState _: LineState) -> SyntaxLineResult {
        var scanner = LineScanner(line)
        if let marker = Self.documentMarkers.first(where: { scanner.hasPrefix($0) }) {
            scanner.advance(by: marker.count)
            scanner.emit(from: 0, role: .punctuation)
        }
        while !scanner.isAtEnd {
            scanToken(&scanner)
        }
        return SyntaxLineResult(tokens: scanner.tokens, endState: .normal)
    }

    private func scanToken(_ scanner: inout LineScanner) {
        guard let unit = scanner.current else {
            return
        }
        let start = scanner.position
        let afterSpace = scanner.peek(-1).map(CodeUnit.isWhitespace) ?? true
        if unit == CodeUnit.hash, afterSpace {
            scanner.advanceToEnd()
            scanner.emit(from: start, role: .comment)
        } else if CodeUnit.isWhitespace(unit) {
            scanner.advance()
        } else if unit == CodeUnit.quote || unit == CodeUnit.apostrophe {
            scanner.advance()
            _ = scanner.scan(through: [unit], allowsEscapes: unit == CodeUnit.quote)
            scanner.emit(from: start, role: scanner.current == CodeUnit.colon ? .type : .string)
        } else if isIndicator(unit, in: scanner) {
            scanner.advance()
            scanner.emit(from: start, role: .punctuation)
        } else if Self.anchorPrefixes.contains(unit), let next = scanner.peek(1), CodeUnit.isIdentifierPart(next) {
            scanner.advance()
            scanner.advance { !CodeUnit.isWhitespace($0) && !Self.flowIndicators.contains($0) }
            scanner.emit(from: start, role: .function)
        } else {
            scanPlainScalar(&scanner)
        }
    }

    /// `-`/`:`/`?` followed by whitespace or the line end, or a flow indicator.
    private func isIndicator(_ unit: UInt16, in scanner: LineScanner) -> Bool {
        if Self.flowIndicators.contains(unit) {
            return true
        }
        guard unit == CodeUnit.minus || unit == CodeUnit.colon || unit == CodeUnit.unit("?") else {
            return false
        }
        return scanner.peek(1).map(CodeUnit.isWhitespace) ?? true
    }

    /// A plain scalar up to `: `, ` #`, a flow indicator or the line end; then classified.
    private func scanPlainScalar(_ scanner: inout LineScanner) {
        let start = scanner.position
        var end = start
        while let unit = scanner.current, !Self.flowIndicators.contains(unit) {
            if isIndicator(unit, in: scanner), unit == CodeUnit.colon {
                break
            }
            if unit == CodeUnit.hash, scanner.peek(-1).map(CodeUnit.isWhitespace) == true {
                break
            }
            scanner.advance()
            if !CodeUnit.isWhitespace(unit) {
                end = scanner.position
            }
        }
        let word = Array(scanner.units[start ..< end])
        guard let role = classify(word, isKey: scanner.current == CodeUnit.colon) else {
            return
        }
        scanner.emit(range: start ..< end, role: role)
    }

    private func classify(_ word: [UInt16], isKey: Bool) -> SyntaxTokenRole? {
        if isKey {
            return .type
        }
        if Self.literals.contains(String(decoding: word, as: UTF16.self).lowercased()) {
            return .keyword
        }
        return Self.isNumber(word) ? .number : nil
    }

    private static func isNumber(_ word: [UInt16]) -> Bool {
        var probe = LineScanner(units: word)
        if probe.current == CodeUnit.minus || probe.current == CodeUnit.plus {
            probe.advance()
        }
        guard let first = probe.current, CodeUnit.isDigit(first) else {
            return false
        }
        probe.scanNumber()
        return probe.isAtEnd
    }
}
