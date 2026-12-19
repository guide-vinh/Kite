import Foundation

/// A pipe table of a hub Markdown file (`projects.md`, `ledger.md`; HUBV2): its header cells and its body rows, each
/// row with the line it came from. Pure (`HubMarkdownTableTests`). Tolerant of hand edits: leading and trailing pipes
/// are optional, `\|` is a literal pipe, and a body row may have more or fewer cells than the header (the reader of
/// the table decides what to do with it, `cellCountMatches`).
struct HubMarkdownTable: Sendable, Equatable {
    /// One body row: its trimmed cells and its line as written.
    struct Row: Sendable, Equatable {
        let cells: [String]
        let line: String

        /// The cell at `index`, empty when the row is shorter.
        func cell(_ index: Int?) -> String {
            guard let index, cells.indices.contains(index) else {
                return ""
            }
            return cells[index]
        }

        /// Whether every cell is empty (a template's placeholder row).
        var isBlank: Bool {
            cells.allSatisfy(\.isEmpty)
        }
    }

    let header: [String]
    let rows: [Row]

    private static let pipe: Character = "|"
    private static let escape: Character = "\\"
    private static let separatorCharacters: Set<Character> = ["-", ":", " ", "\t"]

    /// The index of the first header cell equal to one of `names` (case and spacing ignored); `nil` when none is.
    func column(_ names: [String]) -> Int? {
        let wanted = Set(names.map(Self.normalized))
        return header.firstIndex { wanted.contains(Self.normalized($0)) }
    }

    /// Whether `row` has as many cells as the header.
    func cellCountMatches(_ row: Row) -> Bool {
        row.cells.count == header.count
    }

    /// Every table in `text`, in order: a pipe line directly followed by a separator line (`|---|---|`) starts one;
    /// the pipe lines after it are its rows, up to the first line that is not one.
    static func tables(in text: String) -> [HubMarkdownTable] {
        let lines = text.split(separator: "\n", omittingEmptySubsequences: false).map { String($0) }
        var tables: [HubMarkdownTable] = []
        var index = 0
        while index < lines.count {
            guard index + 1 < lines.count, isPipeLine(lines[index]), isSeparator(lines[index + 1]) else {
                index += 1
                continue
            }
            let header = cells(of: lines[index])
            var rows: [Row] = []
            index += 2
            while index < lines.count, isPipeLine(lines[index]) {
                rows.append(Row(
                    cells: cells(of: lines[index]),
                    line: lines[index].trimmingCharacters(in: .whitespaces)
                ))
                index += 1
            }
            tables.append(HubMarkdownTable(header: header, rows: rows))
        }
        return tables
    }

    /// A header name compared case- and spacing-insensitively ("Session  Name" is "session name").
    static func normalized(_ name: String) -> String {
        name.lowercased().split(whereSeparator: \.isWhitespace).joined(separator: " ")
    }

    private static func isPipeLine(_ line: String) -> Bool {
        line.trimmingCharacters(in: .whitespaces).first == pipe
    }

    private static func isSeparator(_ line: String) -> Bool {
        let trimmed = line.trimmingCharacters(in: .whitespaces)
        return trimmed.contains("-") && trimmed.allSatisfy { $0 == pipe || separatorCharacters.contains($0) }
    }

    /// The trimmed cells of a pipe line; `\|` stays a pipe inside a cell.
    private static func cells(of line: String) -> [String] {
        var body = Substring(line.trimmingCharacters(in: .whitespaces))
        if body.first == pipe {
            body = body.dropFirst()
        }
        if body.last == pipe, body.dropLast().last != escape {
            body = body.dropLast()
        }
        var cells: [String] = []
        var current = ""
        var previous: Character?
        for character in body {
            if character == pipe, previous != escape {
                cells.append(current)
                current = ""
            } else if character == pipe {
                current.removeLast()
                current.append(character)
            } else {
                current.append(character)
            }
            previous = character
        }
        cells.append(current)
        return cells.map { $0.trimmingCharacters(in: .whitespaces) }
    }
}
