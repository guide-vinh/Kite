@testable import Kite
import Testing

/// Arrow keys among the theme swatches (Floating Glass piece D: one row of six, Kite Sky … High Contrast): one step,
/// no wrap; up and down stay put. The rule itself still handles several rows (checked with three columns).
struct ThemeGridNavigationTests {
    private func move(_ theme: ThemeID, _ direction: ThemeGridNavigation.Direction, columns: Int = 6) -> ThemeID {
        ThemeGridNavigation.theme(from: theme, moving: direction, columns: columns)
    }

    @Test func swatchesAreOneRowOfTheSixThemes() {
        #expect(Limits.themeGridColumns == 6)
        #expect(ThemeID.allCases == [.kiteSky, .graphite, .paper, .fern, .dusk, .highContrast])
    }

    @Test func horizontalMovesStopAtTheEnds() {
        #expect(move(.kiteSky, .right) == .graphite)
        #expect(move(.paper, .right) == .fern)
        #expect(move(.highContrast, .right) == .highContrast)
        #expect(move(.kiteSky, .left) == .kiteSky)
        #expect(move(.dusk, .left) == .fern)
    }

    @Test func verticalMovesStayInTheOneRow() {
        #expect(move(.kiteSky, .down) == .kiteSky)
        #expect(move(.dusk, .up) == .dusk)
    }

    @Test func severalRowsStillMoveBetweenRows() {
        #expect(move(.kiteSky, .down, columns: 3) == .fern)
        #expect(move(.paper, .right, columns: 3) == .paper)
        #expect(move(.dusk, .up, columns: 3) == .graphite)
        #expect(move(.highContrast, .down, columns: 3) == .highContrast)
    }

    @Test func noColumnsLeavesTheFocusWhereItIs() {
        #expect(ThemeGridNavigation.theme(from: .dusk, moving: .right, columns: 0) == .dusk)
    }
}
