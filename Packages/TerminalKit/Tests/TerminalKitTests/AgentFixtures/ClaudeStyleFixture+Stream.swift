/// The bytes of the Claude-style session, one chunk per frame, as Ink writes them (see `ClaudeStyleFixture`).
extension ClaudeStyleFixture {
    typealias Sequences = AgentSequences

    /// The line the full redraw puts between the welcome box and the live area.
    static let compactedLine = AgentLine([
        .styled(Sequences.dim, "\u{273B} Conversation compacted (ctrl+o for history)"),
    ])

    /// Rows the live area takes, plus the empty row the cursor waits on after it.
    static var liveRowCount: Int {
        live(0).count + 1
    }

    static func write(_ lines: [AgentLine]) -> String {
        lines.map { $0.bytes + Sequences.newline }.joined()
    }

    static func synchronized(_ body: String) -> String {
        Sequences.beginSynchronized + body + Sequences.endSynchronized
    }

    /// Frame 0: the transcript and the first live area. Frame k > 0: erase the previous live area, maybe write one
    /// answer line, write the new live area.
    static func chunk(frame: Int) -> String {
        guard frame > 0 else {
            return synchronized(Sequences.hideCursor + write(welcome + transcript + live(0)))
        }
        let answerLines = frame % answerEvery == 0 ? [answer(frame / answerEvery)] : []
        return synchronized(Sequences.eraseLines(liveRowCount) + write(answerLines + live(frame)))
    }

    /// Frames `0 ..< count`, one chunk each.
    static func chunks(count: Int = frameCount) -> [[UInt8]] {
        (0 ..< count).map { Array(chunk(frame: $0).utf8) }
    }

    /// One keystroke in the input box after frame `frame`: the live area repainted with one more typed character,
    /// and nothing else (Ink repaints the whole live area on every state change).
    static func keystroke(after frame: Int) -> String {
        synchronized(Sequences.eraseLines(liveRowCount) + write(live(frame + 1)))
    }

    /// Ink's clear-and-rewrite after frame `frame`: the screen and the scrollback erased, then the welcome box, the
    /// compacted line and the live area.
    static func fullRedraw(after frame: Int) -> String {
        synchronized(
            Sequences.eraseScreen + Sequences.eraseScrollback + Sequences.home
                + write(welcome + [compactedLine] + live(frame))
        )
    }

    /// The screen rows after `fullRedraw(after:)`, blank rows at the end.
    static func linesAfterFullRedraw(_ frame: Int) -> [String] {
        let shown = (welcome + [compactedLine] + live(frame)).map(\.text)
        return shown + Array(repeating: "", count: max(0, rows - shown.count))
    }
}
