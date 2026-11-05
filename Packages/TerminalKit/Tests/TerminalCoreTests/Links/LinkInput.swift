@testable import TerminalCore

/// Helpers for the T12 link and find tests.
enum LinkInput {
    /// `OSC 8 ; [id=…] ; uri ST`.
    static func open(_ uri: String, id: String? = nil) -> [UInt8] {
        OSCInput.st("8;" + (id.map { "id=" + $0 } ?? "") + ";" + uri)
    }

    /// `OSC 8 ; ; ST`: ends the open link.
    static let close = OSCInput.st("8;;")

    /// A range of cells on `line` from `start` to `end` (exclusive).
    static func cells(_ line: Int, _ start: Int, _ end: Int) -> Range<TerminalTextPosition> {
        TerminalTextPosition(line: line, column: start) ..< TerminalTextPosition(line: line, column: end)
    }

    /// The cells of `text` on one line, one narrow character per column from `column`.
    static func textCells(_ text: String, line: Int = 0, column: Int = 0) -> [TerminalTextCell] {
        text.unicodeScalars.enumerated().map { offset, scalar in
            TerminalTextCell(line: line, column: column + offset, end: column + offset + 1, scalars: [scalar])
        }
    }
}
