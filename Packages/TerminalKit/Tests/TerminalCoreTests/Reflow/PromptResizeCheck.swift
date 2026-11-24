@testable import TerminalCore
import TerminalInputFixtures

/// Steps of the prompt resize tests (brief G1-B2): the history before the prompt, the expected rows, and the normal
/// screen's rows as text.
enum PromptResizeCheck {
    /// `count` lines of earlier output, each ending in CR LF.
    static func history(_ count: Int) -> [String] {
        (0 ..< count).map { "history line \($0 + 1)" }
    }

    static func historyBytes(_ lines: [String]) -> [UInt8] {
        Array(lines.map { $0 + "\r\n" }.joined().utf8)
    }

    /// `text` cut into rows of `columns` characters (ASCII only), trailing spaces of each row removed.
    static func wrapped(_ text: String, columns: Int) -> [String] {
        var rows: [String] = []
        var rest = Substring(text)
        repeat {
            rows.append(trimmed(String(rest.prefix(columns))))
            rest = rest.dropFirst(columns)
        } while !rest.isEmpty
        return rows
    }

    /// Scrollback lines, then the normal grid's rows, as text with trailing spaces removed; trailing empty rows
    /// dropped. A soft-wrapped row is one entry, as on screen.
    static func rows(of screen: TerminalScreen) -> [String] {
        ReflowStream.lines(of: screen).map { line in
            var text = String.UnicodeScalarView()
            for column in 0 ..< line.columns where line.width(at: column) != .wideTail {
                text.append(contentsOf: line.characters(at: column))
            }
            return trimmed(String(text))
        }
    }

    /// The rows of the screen shown (the alternate one while it is active), as text with trailing spaces removed.
    static func shownRows(of screen: TerminalScreen) -> [String] {
        (0 ..< screen.rows).map { index in
            let row = screen.row(at: index)
            var text = String.UnicodeScalarView()
            for cell in row.cells where cell.width != .wideTail {
                text.append(contentsOf: row.characters(of: cell))
            }
            return trimmed(String(text))
        }
    }

    /// The emulator after `history`, zsh's start at the case's old width.
    static func started(_ capture: ZshResizeCase, history: [String]) -> TerminalEmulator {
        var emulator = TerminalEmulator(columns: capture.fromColumns, rows: ZshResizeCapture.rows)
        emulator.feed(historyBytes(history) + capture.startBytes)
        return emulator
    }

    static func trimmed(_ text: String) -> String {
        var text = text
        while text.last == " " {
            text.removeLast()
        }
        return text
    }
}
