@testable import Kite
import Testing

/// Arrow keys in the 3 × 2 theme grid (Kite Sky, Graphite, Paper / Fern, Dusk, High Contrast): one step, no wrap.
struct ThemeGridNavigationTests {
    private func move(_ theme: ThemeID, _ direction: ThemeGridNavigation.Direction) -> ThemeID {
        ThemeGridNavigation.theme(from: theme, moving: direction, columns: Limits.themeGridColumns)
    }

    @Test func gridIsThreeColumnsOfTheSixThemes() {
        #expect(Limits.themeGridColumns == 3)
        #expect(ThemeID.allCases == [.kiteSky, .graphite, .paper, .fern, .dusk, .highContrast])
    }

    @Test func horizontalMovesStayInTheRow() {
        #expect(move(.kiteSky, .right) == .graphite)
        #expect(move(.graphite, .right) == .paper)
        #expect(move(.paper, .right) == .paper)
        #expect(move(.fern, .left) == .fern)
        #expect(move(.dusk, .left) == .fern)
        #expect(move(.highContrast, .right) == .highContrast)
    }

    @Test func verticalMovesChangeTheRowAndStopAtTheEdges() {
        #expect(move(.kiteSky, .down) == .fern)
        #expect(move(.paper, .down) == .highContrast)
        #expect(move(.dusk, .up) == .graphite)
        #expect(move(.graphite, .up) == .graphite)
        #expect(move(.highContrast, .down) == .highContrast)
    }

    @Test func noColumnsLeavesTheFocusWhereItIs() {
        #expect(ThemeGridNavigation.theme(from: .dusk, moving: .right, columns: 0) == .dusk)
    }
}
