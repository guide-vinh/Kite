/// Pure checks on one Markdown source line (leading tabs already expanded, `expandingTabs(_:)`): indentation,
/// headings, thematic breaks and block quote markers. Lists, fences and tables have their own types.
enum MarkdownLine {
    /// Columns a leading tab advances to (CommonMark's tab stop).
    static let tabStop = 4
    /// Indentation from which a line is indented code (outside a paragraph) rather than a block start.
    static let codeIndent = 4

    /// `line` with tabs in its leading whitespace replaced by spaces up to the next tab stop.
    static func expandingTabs(_ line: Substring) -> String {
        guard line.prefix(while: { $0 == " " || $0 == "\t" }).contains("\t") else {
            return String(line)
        }
        var result = ""
        var column = 0
        var rest = line[...]
        while let first = rest.first, first == " " || first == "\t" {
            let width = first == "\t" ? tabStop - column % tabStop : 1
            result += String(repeating: " ", count: width)
            column += width
            rest = rest.dropFirst()
        }
        return result + rest
    }

    static func isBlank(_ line: String) -> Bool {
        line.allSatisfy(\.isWhitespace)
    }

    /// Leading spaces of `line`.
    static func indentation(_ line: String) -> Int {
        line.prefix { $0 == " " }.count
    }

    /// `line` without up to `columns` leading spaces.
    static func droppingIndent(_ line: String, columns: Int) -> String {
        String(line.dropFirst(min(columns, indentation(line))))
    }

    /// `#`…`######` then a space or the line's end: the level and the text without a closing `#` run.
    static func atxHeading(_ line: String) -> (level: Int, text: String)? {
        guard indentation(line) < codeIndent else {
            return nil
        }
        let trimmed = line.drop { $0 == " " }
        let level = trimmed.prefix { $0 == "#" }.count
        let rest = trimmed.dropFirst(level)
        guard (1 ... 6).contains(level), rest.isEmpty || rest.first == " " || rest.first == "\t" else {
            return nil
        }
        var text = rest.trimmingWhitespace()
        let closing = text.reversed().prefix { $0 == "#" }.count
        if closing > 0 {
            let before = text.dropLast(closing)
            if before.isEmpty || before.last == " " {
                text = before.trimmingWhitespace()
            }
        }
        return (level, String(text))
    }

    /// A setext underline under a paragraph: `===` (level 1) or `---` (level 2).
    static func setextLevel(_ line: String) -> Int? {
        guard indentation(line) < codeIndent else {
            return nil
        }
        let trimmed = line.trimmingWhitespace()
        guard let first = trimmed.first, first == "=" || first == "-", trimmed.allSatisfy({ $0 == first }) else {
            return nil
        }
        return first == "=" ? 1 : 2
    }

    /// Three or more `-`, `*` or `_` (the same character), optionally separated by spaces.
    static func isRule(_ line: String) -> Bool {
        guard indentation(line) < codeIndent else {
            return false
        }
        let marks = line.filter { $0 != " " && $0 != "\t" }
        guard let first = marks.first, "-*_".contains(first), marks.count >= 3 else {
            return false
        }
        return marks.allSatisfy { $0 == first }
    }

    /// The text after a block quote's `>` (and one optional space); `nil` when `line` is no quote line.
    static func quoteContent(_ line: String) -> String? {
        guard indentation(line) < codeIndent else {
            return nil
        }
        let trimmed = line.drop { $0 == " " }
        guard trimmed.first == ">" else {
            return nil
        }
        let rest = trimmed.dropFirst()
        return String(rest.first == " " ? rest.dropFirst() : rest)
    }
}

extension StringProtocol where SubSequence == Substring {
    /// The text without leading and trailing spaces and tabs.
    func trimmingWhitespace() -> Substring {
        let start = firstIndex { $0 != " " && $0 != "\t" } ?? endIndex
        let end = lastIndex { $0 != " " && $0 != "\t" }.map(index(after:)) ?? start
        return self[start ..< Swift.max(start, end)]
    }
}
