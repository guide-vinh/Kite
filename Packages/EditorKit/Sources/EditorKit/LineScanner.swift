/// A cursor over one line's UTF-16 code units. Positions are UTF-16 offsets; every move is clamped to the line,
/// so no scan can run out of bounds.
struct LineScanner {
    let units: [UInt16]
    private(set) var position = 0
    private(set) var tokens: [SyntaxToken] = []

    init(_ line: String) {
        units = Array(line.utf16)
    }

    init(units: [UInt16]) {
        self.units = units
    }

    var isAtEnd: Bool {
        position >= units.count
    }

    var current: UInt16? {
        peek(0)
    }

    func peek(_ offset: Int) -> UInt16? {
        let index = position + offset
        return index >= 0 && index < units.count ? units[index] : nil
    }

    /// Whether `prefix` starts `offset` units after the cursor.
    func hasPrefix(_ prefix: [UInt16], at offset: Int = 0) -> Bool {
        let start = position + offset
        guard !prefix.isEmpty, start >= 0, start + prefix.count <= units.count else {
            return false
        }
        return units[start ..< start + prefix.count].elementsEqual(prefix)
    }

    mutating func advance(by count: Int = 1) {
        position = min(units.count, position + max(0, count))
    }

    mutating func advanceToEnd() {
        position = units.count
    }

    mutating func skipWhitespace() {
        while let unit = current, CodeUnit.isWhitespace(unit) {
            advance()
        }
    }

    mutating func advance(while predicate: (UInt16) -> Bool) {
        while let unit = current, predicate(unit) {
            advance()
        }
    }

    /// The first non-whitespace unit at or after the cursor, without moving.
    func nextNonWhitespace() -> UInt16? {
        var index = position
        while index < units.count, CodeUnit.isWhitespace(units[index]) {
            index += 1
        }
        return index < units.count ? units[index] : nil
    }

    /// Adds a token from `start` to the cursor (ignored when empty).
    mutating func emit(from start: Int, role: SyntaxTokenRole) {
        emit(range: start ..< max(start, position), role: role)
    }

    /// Adds a token for `range`, clamped to the line (ignored when empty).
    mutating func emit(range: Range<Int>, role: SyntaxTokenRole) {
        let lower = max(0, min(range.lowerBound, units.count))
        let upper = max(lower, min(range.upperBound, units.count))
        guard lower < upper else {
            return
        }
        tokens.append(SyntaxToken(range: lower ..< upper, role: role))
    }

    /// Moves past `terminator`, skipping escaped units when `allowsEscapes`. Returns `false` (cursor at the end)
    /// when the terminator is not on this line.
    mutating func scan(through terminator: [UInt16], allowsEscapes: Bool) -> Bool {
        while !isAtEnd {
            if allowsEscapes, current == CodeUnit.backslash {
                advance(by: 2)
            } else if hasPrefix(terminator) {
                advance(by: terminator.count)
                return true
            } else {
                advance()
            }
        }
        return false
    }

    /// Scans a number literal at the cursor: hex/binary/octal prefixes, `_` separators, a fraction (only when a digit
    /// follows the dot, so `1..<5` stays a range) and an exponent.
    mutating func scanNumber() {
        if current == CodeUnit.digitZero, let marker = peek(1),
           [CodeUnit.lowerX, CodeUnit.lowerB, CodeUnit.lowerO].contains(marker)
        {
            advance(by: 2)
            advance { CodeUnit.isHexDigit($0) || $0 == CodeUnit.underscore }
            return
        }
        advance { CodeUnit.isDigit($0) || $0 == CodeUnit.underscore }
        if current == CodeUnit.dot, let next = peek(1), CodeUnit.isDigit(next) {
            advance()
            advance { CodeUnit.isDigit($0) || $0 == CodeUnit.underscore }
        }
        if current == CodeUnit.lowerE || current == CodeUnit.upperE {
            let signOffset = (peek(1) == CodeUnit.plus || peek(1) == CodeUnit.minus) ? 2 : 1
            if let digit = peek(signOffset), CodeUnit.isDigit(digit) {
                advance(by: signOffset)
                advance { CodeUnit.isDigit($0) }
            }
        }
    }
}
