import CoreKit
@testable import Kite
import Testing

/// UX2-15: one state, one symbol. The expanded row (and the project switcher) draw the states a collapsed tile shows
/// as dots with the same dot, at the tile badge's size; before, a running terminal was a dot on the tile and a terminal
/// glyph in the row.
struct ProjectRailGlyphMarkTests {
    @Test(arguments: [UIScale.medium, UIScale(factor: 1.3)])
    func theRowsDotsAreTheTilesBadges(scale: UIScale) {
        for (glyph, badge) in [(ProjectRailGlyph.dirty, ProjectRailBadge.Kind.dirty), (.terminal, .terminal)] {
            guard case let .dot(size) = glyph.mark() else {
                Issue.record("\(glyph) is not a dot")
                continue
            }
            #expect(scale.length(size) == ProjectRailBadge(kind: badge).diameter(at: scale), "\(glyph)")
        }
    }

    @Test func claudeAndTheBellKeepTheirSymbols() {
        #expect(ProjectRailGlyph.claude.mark() == .symbol(SymbolName.claudeSparkle))
        #expect(ProjectRailGlyph.bell.mark() == .symbol(SymbolName.terminalBell))
    }

    /// POL2: the agent glyph is the running agent's own, from the pill's and the menu bar's source; with Claude Code
    /// and Codex both running the project's agent is Claude Code (`ProjectTerminalStatus`), so the sparkle shows.
    @Test func theAgentGlyphIsTheRunningAgentsOwn() {
        #expect(ProjectRailGlyph.claude.mark(agent: .claude) == .symbol(TerminalAgentKind.claude.markSymbol))
        #expect(ProjectRailGlyph.claude.mark(agent: .codex) == .symbol(SymbolName.codexMark))
        let codex = TerminalForegroundActivity.running(
            processNames: ["codex"],
            includesClaude: false,
            includesCodex: false
        )
        let claude = TerminalForegroundActivity.running(
            processNames: ["claude"], includesClaude: false, includesCodex: false
        )
        #expect(ProjectTerminalStatus(activities: [codex]).agent == .codex)
        #expect(ProjectTerminalStatus(activities: [codex, claude]).agent == .claude)
        #expect(ProjectRailGlyph.bell.mark(agent: .codex) == .symbol(SymbolName.terminalBell))
    }
}
