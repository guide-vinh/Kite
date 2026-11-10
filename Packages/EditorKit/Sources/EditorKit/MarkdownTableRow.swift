/// Pipe table rows: splitting a line into cells, and reading the delimiter row under the header.
enum MarkdownTableRow {
    /// The cells of a table line (outer pipes optional, `\|` is a literal pipe), trimmed; `nil` without any pipe.
    static func cells(_ line: String) -> [String]? {
        guard line.contains("|") else {
            return nil
        }
        var text = line.trimmingWhitespace()
        if text.first == "|" {
            text = text.dropFirst()
        }
        if text.last == "|", !text.hasSuffix("\\|") {
            text = text.dropLast()
        }
        var cells: [String] = []
        var current = ""
        var isEscaped = false
        for character in text {
            if isEscaped {
                current += character == "|" ? "|" : "\\\(character)"
                isEscaped = false
            } else if character == "\\" {
                isEscaped = true
            } else if character == "|" {
                cells.append(String(current.trimmingWhitespace()))
                current = ""
            } else {
                current.append(character)
            }
        }
        if isEscaped {
            current += "\\"
        }
        cells.append(String(current.trimmingWhitespace()))
        return cells
    }

    /// The column alignments of a delimiter row (`| --- | :---: | ---: |`); `nil` when `line` is not one.
    static func alignments(_ line: String) -> [MarkdownTableAlignment]? {
        guard let cells = cells(line), !cells.isEmpty else {
            return nil
        }
        var alignments: [MarkdownTableAlignment] = []
        for cell in cells {
            let dashes = cell.drop { $0 == ":" }.reversed().drop { $0 == ":" }
            guard !dashes.isEmpty, dashes.allSatisfy({ $0 == "-" }) else {
                return nil
            }
            switch (cell.hasPrefix(":"), cell.hasSuffix(":")) {
            case (true, true): alignments.append(.center)
            case (false, true): alignments.append(.trailing)
            default: alignments.append(.leading)
            }
        }
        return alignments
    }

    /// `cells` with exactly `count` entries: padded with empty cells or cut.
    static func fitted(_ cells: [String], to count: Int) -> [String] {
        Array(cells.prefix(count)) + Array(repeating: "", count: max(0, count - cells.count))
    }
}
