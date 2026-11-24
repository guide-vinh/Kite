import Foundation
import SwiftTerm

/// The rows and text of a command's output in a SwiftTerm buffer (brief 49 Peer 4, FR-TERM-23), with the same rules as
/// Kite's own engine (`TerminalCommandBlocks.outputText`): soft-wrapped rows joined (a `BufferLine` continuing the row
/// before it has `isWrapped`), trailing blanks of each line and trailing blank lines dropped.
///
/// Lines are scroll-invariant (`SwiftTermPromptLog`): buffer row = line − `totalLinesTrimmed`.
@MainActor
enum SwiftTermOutputText {
    /// The buffer rows of `lines`; `nil` when the first one is no longer in the buffer.
    static func rows(_ lines: Range<Int>, in terminal: Terminal) -> Range<Int>? {
        let base = terminal.buffer.totalLinesTrimmed
        let rows = (lines.lowerBound - base) ..< (lines.upperBound - base)
        guard rows.lowerBound >= 0, terminal.bufferLine(atRow: rows.lowerBound) != nil else {
            return nil
        }
        return rows
    }

    /// The last row of `rows` that holds text, or nil when none does.
    static func lastTextRow(in rows: Range<Int>, of terminal: Terminal) -> Int? {
        rows.reversed().first { row in
            guard let line = terminal.bufferLine(atRow: row) else {
                return false
            }
            return !text(of: line, in: terminal, trimRight: true).isEmpty
        }
    }

    /// The text of `lines`; `""` when they hold none; `nil` when they left the buffer.
    static func text(_ lines: Range<Int>, in terminal: Terminal) -> String? {
        guard let rows = rows(lines, in: terminal) else {
            return nil
        }
        guard let last = lastTextRow(in: rows, of: terminal) else {
            return ""
        }
        var text = ""
        for row in rows.lowerBound ... last {
            guard let line = terminal.bufferLine(atRow: row) else {
                break
            }
            let continues = row < last && (terminal.bufferLine(atRow: row + 1)?.isWrapped ?? false)
            text += Self.text(of: line, in: terminal, trimRight: !continues)
            if row < last, !continues {
                text += "\n"
            }
        }
        return text
    }

    /// One row's characters (wide tails skipped, empty cells as spaces), trailing blanks dropped when `trimRight`.
    static func text(of line: BufferLine, in terminal: Terminal, trimRight: Bool) -> String {
        let raw = line.translateToString(
            trimRight: trimRight, skipNullCellsFollowingWide: true,
            characterProvider: { terminal.getCharacter(for: $0) }
        )
        let spaced = raw.replacingOccurrences(of: "\u{0}", with: " ")
        guard trimRight else {
            return spaced
        }
        return String(spaced.reversed().drop { $0 == " " }.reversed())
    }
}
