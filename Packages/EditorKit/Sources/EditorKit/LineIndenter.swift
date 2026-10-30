/// Pure text transforms behind Tab, Shift-Tab and Return.
enum LineIndenter {
    /// The leading spaces and tabs of `line`.
    static func leadingWhitespace(of line: String) -> String {
        String(line.prefix { $0 == " " || $0 == "\t" })
    }

    /// The visual column after `prefix` (a line's text before the caret), tabs advancing to the next tab stop.
    static func column(after prefix: String, tabWidth: Int) -> Int {
        let width = max(1, tabWidth)
        return prefix.reduce(0) { column, character in
            character == "\t" ? (column / width + 1) * width : column + 1
        }
    }

    /// What Tab inserts at `column`: a tab, or the spaces up to the next tab stop.
    static func tabInsertion(atColumn column: Int, tabWidth: Int, usesSpaces: Bool) -> String {
        guard usesSpaces else {
            return "\t"
        }
        let width = max(1, tabWidth)
        return String(repeating: " ", count: width - column % width)
    }

    /// One indentation level: a tab or `tabWidth` spaces.
    static func indentUnit(tabWidth: Int, usesSpaces: Bool) -> String {
        usesSpaces ? String(repeating: " ", count: max(1, tabWidth)) : "\t"
    }

    /// `block` (whole lines, possibly ending with `\n`) with `unit` added before every non-empty line.
    static func indent(_ block: String, unit: String) -> String {
        mapLines(block) { line in
            line.isEmpty ? line : unit + line
        }
    }

    /// `block` with one indentation level removed from every line: a leading tab, or up to `tabWidth` spaces.
    static func outdent(_ block: String, tabWidth: Int) -> String {
        mapLines(block) { line in
            if line.hasPrefix("\t") {
                return String(line.dropFirst())
            }
            let spaces = line.prefix { $0 == " " }.count
            return String(line.dropFirst(min(spaces, max(1, tabWidth))))
        }
    }

    /// Splits on `\n` scalars (not `Character`s: `\r\n` is one `Character`, and a mixed-ending file keeps its `\r`).
    private static func mapLines(_ block: String, transform: (String) -> String) -> String {
        block.unicodeScalars.split(separator: "\n", omittingEmptySubsequences: false)
            .map { transform(String(String.UnicodeScalarView($0))) }
            .joined(separator: "\n")
    }
}
