/// The live region of the parity stream (brief KE-B), as `ClaudeStyleFixture.live` but 120 columns wide: the spinner
/// row, the rounded input box (box drawing) with the prompt typed so far, and the status row.
enum ParityLiveRegion {
    static let typedPrompt = "fix the failing tests in Sources/Lantern and explain what changed in the parser"
    /// Columns left free right of the box, so a full repaint's EL never meets a pending wrap.
    static let boxMargin = 2
    static let statusText = "  ? for shortcuts \u{00B7} lantern-model \u{00B7} ctx 42% \u{00B7} branch main"

    /// Rows of the region.
    static var rowCount: Int {
        rows(tick: 0).count
    }

    static func rows(tick: Int) -> [ParityLine] {
        let glyph = ClaudeStyleFixture.spinnerGlyphs[tick % ClaudeStyleFixture.spinnerGlyphs.count]
        let typed = String(typedPrompt.prefix(tick % (typedPrompt.count + 1)))
        var spinner = ParityLine()
        spinner.styled(ClaudeStyleFixture.accent, glyph)
        spinner.text(" Thinking\u{2026} ")
        spinner.styled(AgentSequences.dim, "(\(tick / 10)s \u{00B7} \(tick % 900) tokens \u{00B7} esc to interrupt)")
        let box = AgentLine.roundBox(
            width: ParityStream.columns - boxMargin, content: [[.plain("> " + typed)]],
            border: ClaudeStyleFixture.borderColor
        ).map(ParityLine.init)
        var status = ParityLine()
        status.styled(AgentSequences.dim, statusText)
        return [spinner] + box + [status]
    }
}
