@testable import Kite
import Testing

/// UX2-15: one state, one symbol. The expanded row (and the project switcher) draw the states a collapsed tile shows
/// as dots with the same dot, at the tile badge's size; before, a running terminal was a dot on the tile and a terminal
/// glyph in the row.
struct ProjectRailGlyphMarkTests {
    @Test(arguments: [UIScale.medium, UIScale(factor: 1.3)])
    func theRowsDotsAreTheTilesBadges(scale: UIScale) {
        for (glyph, badge) in [(ProjectRailGlyph.dirty, ProjectRailBadge.Kind.dirty), (.terminal, .terminal)] {
            guard case let .dot(size) = glyph.mark else {
                Issue.record("\(glyph) is not a dot")
                continue
            }
            #expect(scale.length(size) == ProjectRailBadge(kind: badge).diameter(at: scale), "\(glyph)")
        }
    }

    @Test func claudeAndTheBellKeepTheirSymbols() {
        #expect(ProjectRailGlyph.claude.mark == .symbol(SymbolName.claudeSparkle))
        #expect(ProjectRailGlyph.bell.mark == .symbol(SymbolName.terminalBell))
    }
}
