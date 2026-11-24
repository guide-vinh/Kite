/// A Codex-style session (step 50 X1b), hand-written from public knowledge of ratatui/crossterm inline TUIs: nothing
/// here is output of the real tool; every name is invented (crate "lantern-core").
///
/// - An inline viewport of `viewportHeight` rows, drawn with CUP inside DEC 2026 brackets. It starts at the top of
///   an empty screen and moves down as history is inserted.
/// - History is inserted above it the ratatui way (`insert_history_lines`): while the viewport is not at the bottom,
///   `DECSTBM top;rows` + RI pushes it down; then `DECSTBM 1;top`, the cursor on the last history row and `CR LF` +
///   line per line, so rows scrolled out of that region (top margin row 1) go to the scrollback.
/// - The transcript overlay on the alternate screen with DEC 1007 set.
/// - Startup probes: `CSI ? u` then DA1 (crossterm's keyboard-enhancement check), OSC 10/11, DSR 6, DECRQM 2026.
enum CodexStyleFixture {
    typealias Sequences = AgentSequences

    static let columns = 80
    static let rows = 24
    static let viewportHeight = 6
    /// The fixed run: insertions and the history lines each brings (A9 and the scrollback checks).
    static let insertionCount = 40
    static let linesPerInsertion = 2
    static let dim = AgentSequences.dim
    static let bulletColor = AgentSequences.truecolor(red: 110, green: 160, blue: 230)

    /// History line `index`: a command bullet or its result, alternating.
    static func historyLine(_ index: Int) -> AgentLine {
        if index.isMultiple(of: 2) {
            return AgentLine([.styled(bulletColor, "\u{2022}"), .plain(" Ran cargo test -p lantern-core #\(index)")])
        }
        return AgentLine([.styled(dim, "  \u{2514} "), .plain("test result: ok. \(index) passed; 0 failed")])
    }

    /// The viewport's rows in frame `frame`: status, composer, hints.
    static func viewport(frame: Int) -> [AgentLine] {
        [
            AgentLine([.styled(bulletColor, "\u{2022}"), .plain(" Working"),
                       .styled(dim, " (\(frame)s \u{2022} esc to interrupt)")]),
            AgentLine(plain: ""),
            AgentLine([.styled(AgentSequences.bold, "\u{203A} "), .plain("add a test for the parser")]),
            AgentLine(plain: ""),
            AgentLine([.styled(dim, "  enter send   ctrl+t transcript   ctrl+c quit")]),
            AgentLine([.styled(dim, "  100% context left")]),
        ]
    }

    /// The overlay's rows on the alternate screen.
    static var overlay: [AgentLine] {
        [AgentLine([.styled(AgentSequences.bold, "/ T R A N S C R I P T")])]
            + (0 ..< rows - 2).map(historyLine)
            + [AgentLine([.styled(dim, "\u{2191}/\u{2193} scroll   q quit")])]
    }

    /// The startup probes, in the order a crossterm program sends them.
    static let probes = Sequences.kittyKeyboardQuery + Sequences.deviceAttributes + Sequences.foregroundQuery
        + Sequences.backgroundQuery + Sequences.cursorPositionQuery + Sequences.synchronizedOutputQuery

    /// What the history must read once `inserted` lines went in, oldest first: the blank top row the viewport
    /// started under (the first `CR LF` moves off it), then the lines.
    static func expectedHistory(inserted: Int) -> [String] {
        [""] + (0 ..< inserted).map { historyLine($0).text }
    }

    /// The fixed run: the first viewport, then `insertionCount` insertions, each followed by a viewport redraw.
    static func chunks(insertions: Int = insertionCount) -> [[UInt8]] {
        var session = CodexStyleSession()
        var chunks = [session.drawViewport(frame: 0)]
        for insertion in 0 ..< insertions {
            let lines = (0 ..< linesPerInsertion).map { historyLine(insertion * linesPerInsertion + $0) }
            chunks.append(session.insert(lines) + session.drawViewport(frame: insertion + 1))
        }
        return chunks.map { Array($0.utf8) }
    }

    /// The overlay opened (alternate screen, DEC 1007 on), drawn, and nothing else.
    static var openOverlay: String {
        let body = overlay.enumerated().map { row, line in
            Sequences.position(row: row + 1, column: 1) + Sequences.eraseLine + line.bytes
        }.joined()
        return Sequences.alternateScreenOn + Sequences.alternateScrollOn
            + Sequences.beginSynchronized + body + Sequences.endSynchronized
    }

    static let closeOverlay = Sequences.alternateScreenOff
}
