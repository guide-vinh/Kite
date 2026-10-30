/// Multi-line spans shared by the tokenizers.
extension LineScanner {
    /// Scans the rest of a block comment that started at `start` (the opener already consumed, or a previous line's
    /// comment continuing at offset 0) and emits it. Returns the state left open at the end of the line.
    mutating func scanBlockComment(
        from start: Int,
        depth: Int,
        open: [UInt16],
        close: [UInt16],
        nested: Bool
    ) -> LineState {
        var depth = depth
        while !isAtEnd, depth > 0 {
            if nested, hasPrefix(open) {
                depth += 1
                advance(by: open.count)
            } else if hasPrefix(close) {
                depth -= 1
                advance(by: close.count)
            } else {
                advance()
            }
        }
        emit(from: start, role: .comment)
        return depth > 0 ? .blockComment(depth: depth) : .normal
    }

    /// Scans the rest of a string that may span lines and emits it.
    mutating func scanMultiLineString(from start: Int, terminator: [UInt16], allowsEscapes: Bool) -> LineState {
        let closed = scan(through: terminator, allowsEscapes: allowsEscapes)
        emit(from: start, role: .string)
        if closed {
            return .normal
        }
        return .multiLineString(terminator: String(decoding: terminator, as: UTF16.self), allowsEscapes: allowsEscapes)
    }

    /// Scans a single-line string up to its terminator or the end of the line and emits it.
    mutating func scanSingleLineString(from start: Int, terminator: [UInt16], allowsEscapes: Bool) {
        _ = scan(through: terminator, allowsEscapes: allowsEscapes)
        emit(from: start, role: .string)
    }
}
