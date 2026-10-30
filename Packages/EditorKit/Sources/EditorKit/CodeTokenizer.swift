/// A rule-based tokenizer for C-like and script languages, driven by `CodeLanguageRules`
/// (Swift, JavaScript, TypeScript, Python, shell).
///
/// Approximations (by design, no parser): string interpolation (`\(…)`, `${…}`, f-strings) is part of the string;
/// JS regex literals are punctuation and plain text; shell strings and heredocs do not span lines.
struct CodeTokenizer: SyntaxTokenizer {
    let rules: CodeLanguageRules

    func tokenize(line: String, startState: LineState) -> SyntaxLineResult {
        var scanner = LineScanner(line)
        var state = resume(startState, scanner: &scanner)
        while state == .normal, !scanner.isAtEnd {
            state = scanToken(&scanner)
        }
        return SyntaxLineResult(tokens: scanner.tokens, endState: state)
    }

    private func resume(_ state: LineState, scanner: inout LineScanner) -> LineState {
        switch state {
        case .normal, .fencedCode:
            return .normal
        case let .blockComment(depth):
            guard let open = rules.blockCommentOpen, let close = rules.blockCommentClose else {
                return .normal
            }
            return scanner.scanBlockComment(
                from: 0, depth: depth, open: open, close: close, nested: rules.nestedBlockComments
            )
        case let .multiLineString(terminator, allowsEscapes):
            return scanner.scanMultiLineString(
                from: 0, terminator: Array(terminator.utf16), allowsEscapes: allowsEscapes
            )
        }
    }

    /// Scans one token (or one skipped unit) at the cursor and returns the state left open.
    private func scanToken(_ scanner: inout LineScanner) -> LineState {
        guard let unit = scanner.current else {
            return .normal
        }
        let start = scanner.position
        if let open = rules.blockCommentOpen, let close = rules.blockCommentClose, scanner.hasPrefix(open) {
            scanner.advance(by: open.count)
            return scanner.scanBlockComment(
                from: start, depth: 1, open: open, close: close, nested: rules.nestedBlockComments
            )
        }
        if isLineCommentStart(scanner) {
            scanner.advanceToEnd()
            scanner.emit(from: start, role: .comment)
            return .normal
        }
        if let state = scanString(&scanner, tokenStart: start) {
            return state
        }
        if CodeUnit.isDigit(unit) {
            scanner.scanNumber()
            scanner.emit(from: start, role: .number)
        } else if rules.attributePrefixes.contains(unit), let next = scanner.peek(1), isIdentifierStart(next) {
            scanner.advance()
            scanner.advance(while: isIdentifierPart)
            scanner.emit(from: start, role: rules.attributeRole)
        } else if isIdentifierStart(unit) {
            return scanIdentifier(&scanner)
        } else if CodeUnit.punctuation.contains(unit) {
            scanPunctuation(&scanner)
        } else {
            scanner.advance()
        }
        return .normal
    }

    private func isLineCommentStart(_ scanner: LineScanner) -> Bool {
        guard rules.lineCommentPrefixes.contains(where: { scanner.hasPrefix($0) }) else {
            return false
        }
        guard rules.lineCommentNeedsWordBoundary else {
            return true
        }
        return scanner.peek(-1).map(CodeUnit.isWhitespace) ?? true
    }

    /// Scans a string literal at the cursor (Swift raw `#` prefixes included); `nil` when none starts here.
    private func scanString(_ scanner: inout LineScanner, tokenStart: Int) -> LineState? {
        var hashes = 0
        if rules.supportsHashRawStrings {
            while scanner.peek(hashes) == CodeUnit.hash {
                hashes += 1
            }
        }
        guard let delimiter = rules.stringDelimiters.first(where: { scanner.hasPrefix($0.open, at: hashes) }) else {
            return nil
        }
        scanner.advance(by: hashes + delimiter.open.count)
        let terminator = delimiter.close + Array(repeating: CodeUnit.hash, count: hashes)
        let allowsEscapes = delimiter.allowsEscapes && hashes == 0
        if delimiter.isMultiLine {
            return scanner.scanMultiLineString(from: tokenStart, terminator: terminator, allowsEscapes: allowsEscapes)
        }
        scanner.scanSingleLineString(from: tokenStart, terminator: terminator, allowsEscapes: allowsEscapes)
        return .normal
    }

    /// keyword > capitalized type > function call (`name(`) > plain.
    private func scanIdentifier(_ scanner: inout LineScanner) -> LineState {
        let start = scanner.position
        scanner.advance(while: isIdentifierPart)
        let word = Array(scanner.units[start ..< scanner.position])
        if rules.stringPrefixes.contains(word), let state = scanString(&scanner, tokenStart: start) {
            return state
        }
        if rules.keywords.contains(word) {
            scanner.emit(from: start, role: .keyword)
        } else if rules.capitalizedIsType, let first = word.first, CodeUnit.isUppercase(first) {
            scanner.emit(from: start, role: .type)
        } else if scanner.nextNonWhitespace() == CodeUnit.openParen {
            scanner.emit(from: start, role: .function)
        }
        return .normal
    }

    /// A run of operator/bracket units, stopping before a comment opener.
    private func scanPunctuation(_ scanner: inout LineScanner) {
        let start = scanner.position
        scanner.advance()
        while let unit = scanner.current, CodeUnit.punctuation.contains(unit), !isCommentStart(scanner) {
            scanner.advance()
        }
        scanner.emit(from: start, role: .punctuation)
    }

    private func isCommentStart(_ scanner: LineScanner) -> Bool {
        if let open = rules.blockCommentOpen, scanner.hasPrefix(open) {
            return true
        }
        return isLineCommentStart(scanner)
    }

    private func isIdentifierStart(_ unit: UInt16) -> Bool {
        CodeUnit.isIdentifierStart(unit) || rules.extraIdentifierUnits.contains(unit)
    }

    private func isIdentifierPart(_ unit: UInt16) -> Bool {
        CodeUnit.isIdentifierPart(unit) || rules.extraIdentifierUnits.contains(unit)
    }
}
