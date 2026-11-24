/// Blanks the comments and string literals of Swift source so a boundary scan sees code only (TEMB step 1).
///
/// Every blanked character becomes a space and every newline is kept, so line numbers stay true. Covers line and
/// nested block comments, single-line, multi-line and raw (`#"…"#`) strings, and escapes. The code inside a string
/// interpolation `\(…)` stays code, so a symbol used there is still scanned. Regex literals are not recognised: the
/// package uses none, and one could only add a false hit, never hide a real one.
struct SwiftSourceStripper {
    private enum Frame {
        /// Code. `parens` counts open parentheses inside an interpolation; the root frame never closes.
        case code(parens: Int)
        case string(multiline: Bool, hashes: Int)
    }

    private let chars: [Character]
    private var index = 0
    private var output: [Character] = []
    private var stack: [Frame] = [.code(parens: 0)]

    private init(_ source: String) {
        chars = Array(source)
        output.reserveCapacity(chars.count)
    }

    static func strip(_ source: String) -> String {
        var stripper = SwiftSourceStripper(source)
        stripper.run()
        return String(stripper.output)
    }

    private mutating func run() {
        while index < chars.count {
            switch stack.last {
            case let .string(multiline, hashes):
                stepInString(multiline: multiline, hashes: hashes)
            case let .code(parens):
                stepInCode(parens: parens)
            case nil:
                return
            }
        }
    }

    private mutating func stepInCode(parens: Int) {
        let char = chars[index]
        if char == "/", peek(1) == "/" {
            while index < chars.count, !chars[index].isNewline {
                blank(1)
            }
        } else if char == "/", peek(1) == "*" {
            skipBlockComment()
        } else if let opening = stringOpening() {
            blank(opening.length)
            stack.append(.string(multiline: opening.multiline, hashes: opening.hashes))
        } else if stack.count > 1, char == "(" {
            stack[stack.count - 1] = .code(parens: parens + 1)
            keep()
        } else if stack.count > 1, char == ")" {
            if parens == 0 {
                stack.removeLast()
                blank(1)
            } else {
                stack[stack.count - 1] = .code(parens: parens - 1)
                keep()
            }
        } else {
            keep()
        }
    }

    private mutating func stepInString(multiline: Bool, hashes: Int) {
        if chars[index] == "\\", matches("#", count: hashes, at: index + 1) {
            let afterHashes = index + 1 + hashes
            if afterHashes < chars.count, chars[afterHashes] == "(" {
                blank(hashes + 2)
                stack.append(.code(parens: 0))
            } else {
                blank(hashes + 2)
            }
            return
        }
        let quotes = multiline ? 3 : 1
        if matches("\"", count: quotes, at: index), matches("#", count: hashes, at: index + quotes) {
            blank(quotes + hashes)
            stack.removeLast()
            return
        }
        blank(1)
    }

    private mutating func skipBlockComment() {
        var depth = 0
        repeat {
            if peek(0) == "/", peek(1) == "*" {
                depth += 1
                blank(2)
            } else if peek(0) == "*", peek(1) == "/" {
                depth -= 1
                blank(2)
            } else {
                blank(1)
            }
        } while depth > 0 && index < chars.count
    }

    /// A string literal starting at `index`: `#`s, then `"` or `"""`.
    private func stringOpening() -> (length: Int, multiline: Bool, hashes: Int)? {
        var hashes = 0
        while peek(hashes) == "#" {
            hashes += 1
        }
        guard peek(hashes) == "\"" else { return nil }
        let multiline = matches("\"", count: 3, at: index + hashes)
        return (hashes + (multiline ? 3 : 1), multiline, hashes)
    }

    private func peek(_ offset: Int) -> Character? {
        let position = index + offset
        return position < chars.count ? chars[position] : nil
    }

    private func matches(_ char: Character, count: Int, at start: Int) -> Bool {
        guard start + count <= chars.count else { return false }
        return chars[start ..< (start + count)].allSatisfy { $0 == char }
    }

    private mutating func keep() {
        output.append(chars[index])
        index += 1
    }

    private mutating func blank(_ count: Int) {
        for _ in 0 ..< count where index < chars.count {
            output.append(chars[index].isNewline ? chars[index] : " ")
            index += 1
        }
    }
}
