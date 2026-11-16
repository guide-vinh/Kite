import Foundation

/// Copy Clean (step 50 A11, FR-TERM-70): the copied text of an agent's screen without its drawing. Pure; both engines
/// run their selection's text through it.
///
/// - **Boxes.** A run of lines whose first visible character is a box-drawing character is a block. In a frame block
///   (Claude Code's rounded input box: `╭ ╮ ╰ ╯ │ ─`), a line made only of frame characters with a horizontal piece
///   (`╭───╮`, `╰───╯`, a `────` rule) is dropped, and a row loses its edge `│` on each side with the one space of
///   padding next to it; what is inside is kept. A block that holds a table junction (`┌ ┐ └ ┘ ├ ┤ ┬ ┴ ┼`) is a table
///   and is kept as drawn, edges included, so its columns stay readable [design choice].
/// - **Agent markers.** `⏺`, `⎿` or `●` as the first visible character of a line goes, with the spaces before and
///   after it; the lines after it lose the indent up to where the marker's text began (Claude Code's 2-space hanging
///   indent), until a line that is indented less or the next marker. Blank lines keep the indent going.
/// - **Trailing spaces** go from every line. Line breaks stay as they are: a program's hard wraps cannot be told from
///   its own line breaks.
public enum TerminalCleanCopy {
    static let frameCharacters: Set<Character> = [
        "\u{2502}", "\u{256D}", "\u{256E}", "\u{2570}", "\u{256F}", "\u{2500}",
    ]
    static let frameHorizontals: Set<Character> = ["\u{256D}", "\u{256E}", "\u{2570}", "\u{256F}", "\u{2500}"]
    static let tableJunctions: Set<Character> = [
        "\u{250C}", "\u{2510}", "\u{2514}", "\u{2518}", "\u{251C}", "\u{2524}", "\u{252C}", "\u{2534}", "\u{253C}",
    ]
    static let agentMarkers: Set<Character> = ["\u{23FA}", "\u{23BF}", "\u{25CF}"]
    static let verticalEdge: Character = "\u{2502}"
    private static let space: Character = " "
    private static let newline: Character = "\n"

    /// `text` (lines joined by `\n`) with frames, agent markers and trailing spaces removed.
    public static func clean(_ text: String) -> String {
        let lines = text.split(separator: newline, omittingEmptySubsequences: false).map(String.init)
        var output: [String] = []
        var hangingIndent: Int?
        var index = lines.startIndex
        while index < lines.endIndex {
            if isBoxed(lines[index]) {
                let end = lines[index...].firstIndex { !isBoxed($0) } ?? lines.endIndex
                output += cleanBlock(Array(lines[index ..< end]))
                hangingIndent = nil
                index = end
                continue
            }
            output.append(unmarked(trimmingTrailingSpaces(lines[index]), hangingIndent: &hangingIndent))
            index += 1
        }
        return output.joined(separator: String(newline))
    }

    /// A line whose first visible character is a frame character or a table junction.
    static func isBoxed(_ line: String) -> Bool {
        guard let first = line.first(where: { $0 != space }) else {
            return false
        }
        return frameCharacters.contains(first) || tableJunctions.contains(first)
    }

    /// One block of boxed lines: a table is kept (trailing spaces trimmed); a frame loses its rules and edges.
    static func cleanBlock(_ lines: [String]) -> [String] {
        if lines.contains(where: { $0.contains(where: tableJunctions.contains) }) {
            return lines.map(trimmingTrailingSpaces)
        }
        var hangingIndent: Int?
        return lines.compactMap { line in
            let trimmed = trimmingTrailingSpaces(line).drop { $0 == space }
            if trimmed.allSatisfy({ frameCharacters.contains($0) || $0 == space }),
               trimmed.contains(where: frameHorizontals.contains)
            {
                return nil // A border or a rule.
            }
            return unmarked(withoutEdges(String(trimmed)), hangingIndent: &hangingIndent)
        }
    }

    /// A frame row without its edge `│` and the one space of padding inside each.
    static func withoutEdges(_ row: String) -> String {
        var inner = Substring(row)
        if inner.first == verticalEdge {
            inner = inner.dropFirst()
            if inner.first == space {
                inner = inner.dropFirst()
            }
        }
        if inner.last == verticalEdge {
            inner = inner.dropLast()
        }
        return trimmingTrailingSpaces(String(inner))
    }

    /// `line` without a leading agent marker (and its spaces), or without the hanging indent of the marker above it.
    static func unmarked(_ line: String, hangingIndent: inout Int?) -> String {
        let indent = line.prefix { $0 == space }.count
        let rest = line.dropFirst(indent)
        if let marker = rest.first, agentMarkers.contains(marker) {
            let afterMarker = rest.dropFirst()
            let gap = afterMarker.prefix { $0 == space }.count
            hangingIndent = indent + 1 + gap
            return String(afterMarker.dropFirst(gap))
        }
        guard let hanging = hangingIndent, !rest.isEmpty else {
            return line // Blank lines keep the hanging indent going.
        }
        guard indent >= hanging else {
            hangingIndent = nil
            return line
        }
        return String(line.dropFirst(hanging))
    }

    static func trimmingTrailingSpaces(_ line: String) -> String {
        var end = line.endIndex
        while end > line.startIndex, line[line.index(before: end)] == space {
            end = line.index(before: end)
        }
        return String(line[..<end])
    }
}
