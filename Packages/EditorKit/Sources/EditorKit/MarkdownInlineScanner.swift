/// Inline Markdown spans on one line: code spans, emphasis/strong, links, HTML comments, backslash escapes.
/// Unclosed markers are left plain. Role mapping: see `MarkdownTokenizer`.
struct MarkdownInlineScanner {
    private static let commentOpen = Array("<!--".utf16)
    private static let commentClose = Array("-->".utf16)
    private static let strongMarkers: [[UInt16]] = [Array("**".utf16), Array("__".utf16)]

    private(set) var scanner: LineScanner

    mutating func scanToEnd() {
        while let unit = scanner.current {
            if unit == CodeUnit.backslash {
                scanner.advance(by: 2)
            } else if scanner.hasPrefix(Self.commentOpen) {
                let start = scanner.position
                _ = scanner.scan(through: Self.commentClose, allowsEscapes: false)
                scanner.emit(from: start, role: .comment)
            } else if unit == CodeUnit.backtick {
                scanCodeSpan()
            } else if unit == CodeUnit.openBracket {
                scanLink()
            } else if unit == CodeUnit.star || (unit == CodeUnit.underscore && isAtWordStart) {
                scanEmphasis(unit)
            } else {
                scanner.advance()
            }
        }
    }

    /// `_` only opens emphasis at a word start, so `snake_case` stays plain.
    private var isAtWordStart: Bool {
        guard let previous = scanner.peek(-1) else {
            return true
        }
        return !CodeUnit.isIdentifierPart(previous)
    }

    /// A run of n backticks closed by the same run; unclosed → the run is plain.
    private mutating func scanCodeSpan() {
        let start = scanner.position
        var length = 0
        while scanner.peek(length) == CodeUnit.backtick {
            length += 1
        }
        let fence = Array(repeating: CodeUnit.backtick, count: length)
        scanner.advance(by: length)
        var probe = scanner
        guard probe.scan(through: fence, allowsEscapes: false) else {
            return
        }
        scanner = probe
        scanner.emit(from: start, role: .string)
    }

    private mutating func scanEmphasis(_ unit: UInt16) {
        let start = scanner.position
        let marker = Self.strongMarkers.first { scanner.hasPrefix($0) && $0.first == unit } ?? [unit]
        scanner.advance(by: marker.count)
        var probe = scanner
        guard probe.current.map(CodeUnit.isWhitespace) == false,
              probe.scan(through: marker, allowsEscapes: true)
        else {
            return
        }
        scanner = probe
        scanner.emit(from: start, role: .type)
    }

    /// `[text](destination)`; `[text]` alone (reference link) highlights the text only.
    private mutating func scanLink() {
        let open = scanner.position
        var probe = scanner
        probe.advance()
        guard probe.scan(through: [CodeUnit.closeBracket], allowsEscapes: true) else {
            scanner.advance()
            return
        }
        let close = probe.position - 1
        // `probe` only moved (scanning emits nothing), so adopting it keeps every token emitted so far.
        scanner = probe
        scanner.emit(range: open ..< open + 1, role: .punctuation)
        scanner.emit(range: open + 1 ..< close, role: .function)
        scanner.emit(range: close ..< close + 1, role: .punctuation)
        guard scanner.current == CodeUnit.openParen else {
            return
        }
        let destination = scanner.position
        var target = scanner
        guard target.scan(through: [CodeUnit.closeParen], allowsEscapes: true) else {
            return
        }
        scanner = target
        scanner.emit(range: destination ..< destination + 1, role: .punctuation)
        scanner.emit(range: destination + 1 ..< scanner.position - 1, role: .string)
        scanner.emit(range: scanner.position - 1 ..< scanner.position, role: .punctuation)
    }
}
