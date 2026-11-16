/// The inline-viewport state of `CodexStyleFixture` (where the viewport is) and the bytes that draw it and insert
/// history above it, following ratatui's `insert_history_lines` (public source, rewritten here by hand).
struct CodexStyleSession {
    typealias Sequences = AgentSequences
    typealias Fixture = CodexStyleFixture

    /// The viewport's first row, 0-based.
    private(set) var viewportTop = 0

    var viewportBottom: Int {
        viewportTop + Fixture.viewportHeight
    }

    /// The viewport redrawn in place, the cursor left in the composer.
    func drawViewport(frame: Int) -> String {
        let rows = Fixture.viewport(frame: frame).enumerated().map { offset, line in
            Sequences.position(row: viewportTop + offset + 1, column: 1) + Sequences.eraseLine + line.bytes
        }.joined()
        let cursor = Sequences.position(row: viewportTop + Fixture.composerRow + 1, column: Fixture.composerColumn)
        return Sequences.beginSynchronized + rows + cursor + Sequences.endSynchronized
    }

    /// `lines` inserted above the viewport: first the viewport pushed down with RI while it is not at the bottom,
    /// then `CR LF` + line for each line inside `DECSTBM 1;top`, starting on the last history row.
    mutating func insert(_ lines: [AgentLine]) -> String {
        var text = ""
        let cursorTop = max(viewportTop - 1, 0)
        if viewportBottom < Fixture.rows {
            let amount = min(lines.count, Fixture.rows - viewportBottom)
            text += Sequences.scrollRegion(top: viewportTop + 1, bottom: Fixture.rows)
            text += Sequences.position(row: viewportTop + 1, column: 1)
            text += String(repeating: Sequences.reverseIndex, count: amount)
            text += Sequences.resetScrollRegion
            viewportTop += amount
        }
        text += Sequences.scrollRegion(top: 1, bottom: viewportTop)
        text += Sequences.position(row: cursorTop + 1, column: 1)
        for line in lines {
            text += Sequences.newline + line.bytes
        }
        return text + Sequences.resetScrollRegion
    }
}

extension CodexStyleFixture {
    /// The composer's row inside the viewport and the column after its prompt (1-based, as CUP).
    static let composerRow = 2
    static let composerColumn = 28
}
