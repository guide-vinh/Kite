/// A Claude-Code-style session (step 50 X1b), hand-written from public knowledge of Ink-based TUIs: nothing here is
/// output of the real tool, and every name is invented (project "lantern", agent "Sample Agent").
///
/// - Transcript ("static" output, written once): a rounded welcome box with the block-element logo, `⏺` bullets,
///   `⎿` results, one line with truecolor, 256-colour, dim, italic, strikethrough and curly underline.
/// - Live area (repainted on every frame, inside DEC 2026 brackets, erased first with Ink's cursor-up + erase-line):
///   the spinner (`· ✢ ✳ ✶ ✻ ✽`), the input box redrawn on each keystroke, a hint line.
/// - Every `answerEvery` frames one answer line is written above the live area, so the transcript grows and scrolls.
/// - `fullRedraw`: `CSI 2 J`, `CSI 3 J`, home, then the screen reprinted (Ink's clear-and-rewrite).
enum ClaudeStyleFixture {
    static let columns = 80
    static let rows = 24
    static let boxWidth = 48
    static let spinnerGlyphs = ["\u{00B7}", "\u{2722}", "\u{2733}", "\u{2736}", "\u{273B}", "\u{273D}"]
    static let bullet = "\u{23FA}"
    static let result = "\u{23BF}"
    /// Frames of the fixed run (A9 and the screen checks).
    static let frameCount = 48
    static let answerEvery = 4
    static let typedPrompt = "fix the failing tests in Sources/Lantern"
    static let accent = AgentSequences.truecolor(red: 215, green: 119, blue: 87)
    static let bulletColor = AgentSequences.truecolor(red: 120, green: 190, blue: 120)
    static let addedColor = AgentSequences.indexedColor(114)
    static let borderColor = AgentSequences.indexedColor(244)

    /// The spans of the styled transcript line, by text, for the style checks.
    enum StyledSpan {
        static let removed = "old value"
        static let added = "+ new value"
        static let note = "note"
        static let typo = "tpyo"
        static let hint = "(ctrl+o to expand)"
    }

    static var welcome: [AgentLine] {
        let logo = [
            [AgentLine.styled(accent, " \u{2590}\u{259B}\u{2588}\u{2588}\u{2588}\u{259C}\u{258C}"),
             AgentLine.plain("   Sample Agent v0.0.1")],
            [AgentLine.styled(accent, "\u{259D}\u{259C}\u{2588}\u{2588}\u{2588}\u{2588}\u{2588}\u{259B}\u{2598}"),
             AgentLine.plain("  Lantern Model \u{00B7} demo")],
            [AgentLine.styled(accent, "  \u{2598}\u{2598} \u{259D}\u{259D}"), AgentLine.plain("    ~/work/lantern")],
        ]
        return AgentLine.roundBox(width: boxWidth, content: logo, border: accent)
    }

    static var styledLine: AgentLine {
        AgentLine([
            .plain("  \(result)  "), .styled(AgentSequences.strikethrough, StyledSpan.removed), .plain(" "),
            .styled(addedColor, StyledSpan.added), .plain(" "), .styled(AgentSequences.italic, StyledSpan.note),
            .plain(" "), .styled(AgentSequences.curlyUnderline, StyledSpan.typo), .plain(" "),
            .styled(AgentSequences.dim, StyledSpan.hint),
        ])
    }

    static var transcript: [AgentLine] {
        [
            AgentLine(plain: ""),
            AgentLine([.styled(AgentSequences.dim, "> "), .plain("explain the parser")]),
            AgentLine([.styled(bulletColor, bullet), .plain(" I'll read the parser first.")]),
            AgentLine([.styled(bulletColor, bullet), .styled(AgentSequences.bold, " Read"),
                       .plain("(Sources/Lantern/Parser.swift)")]),
            AgentLine(plain: "  \(result)  Read 120 lines"),
            AgentLine([.styled(bulletColor, bullet), .styled(AgentSequences.bold, " Update"),
                       .plain("(Sources/Lantern/Parser.swift)")]),
            styledLine,
        ]
    }

    static func answer(_ index: Int) -> AgentLine {
        AgentLine([.styled(bulletColor, bullet), .plain(" Step \(index): checked Sources/Lantern/File\(index).swift")])
    }

    /// The live area of frame `frame`: spinner, input box with the prompt typed so far, hint.
    static func live(_ frame: Int) -> [AgentLine] {
        let glyph = spinnerGlyphs[frame % spinnerGlyphs.count]
        let typed = String(typedPrompt.prefix(min(frame, typedPrompt.count)))
        let spinner = AgentLine([
            .styled(accent, glyph), .plain(" Thinking\u{2026} "),
            .styled(AgentSequences.dim, "(\(frame / 10)s \u{00B7} esc to interrupt)"),
        ])
        let input = AgentLine.roundBox(width: boxWidth, content: [[.plain("> " + typed)]], border: borderColor)
        return [spinner] + input + [AgentLine([.styled(AgentSequences.dim, "  ? for shortcuts")])]
    }

    /// Answer lines written by the end of frame `frame` (frame 0 is the first live area).
    static func answers(through frame: Int) -> [AgentLine] {
        stride(from: answerEvery, through: frame, by: answerEvery).map { answer($0 / answerEvery) }
    }

    /// Everything a person would read after frame `frame`, oldest first: the transcript, the answers, the live area
    /// as it is now, then the empty row the cursor waits on.
    static func lines(after frame: Int) -> [AgentLine] {
        welcome + transcript + answers(through: frame) + live(frame) + [AgentLine(plain: "")]
    }
}
