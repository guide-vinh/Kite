import CoreGraphics
import Foundation
import LiveCheckCore
import Testing

/// HARNESS2: the terminal rows' expectations brought up to the app of main ebca72c4 (LC2.md "AXSLOT"): the
/// attention marks of step 50 A3 (I, M, O) and a maximized terminal that keeps the rail collapsed (N, O).
@Suite("HARNESS2 terminal row expectations")
struct HarnessTwoExpectationTests {
    // MARK: Attention marks (I, M, O)

    @Test func aPillThatNeedsYouIsMarkedNeedsYou() {
        // AXSLOT I: the pill of the tab not selected read exactly this after the bell.
        let texts: [String?] = ["Running, zsh, Needs you", nil]
        #expect(AttentionMark.pill(texts) == .needsYou)
        #expect(TerminalText.pillNeedsYou(texts) && TerminalText.pillHasMark(texts))
    }

    @Test func aBellMarkAloneIsNotNeedsYou() {
        let texts: [String?] = ["Running, zsh, Bell rang"]
        #expect(AttentionMark.pill(texts) == .bell)
        #expect(!TerminalText.pillNeedsYou(texts))
    }

    @Test func aBellInViewMarksOnlyWithReduceMotion() {
        // Hosted runner, Reduce Motion on: the tab in view read "Running, zsh, Bell rang" (seen, so not "Needs you").
        #expect(AttentionMark.inViewBell(reduceMotion: false) == nil)
        #expect(AttentionMark.inViewBell(reduceMotion: true) == .bell)
        #expect(AttentionMark.pill(["Running, zsh, Bell rang", "Close Tab"]) == .bell)
    }

    @Test func aPillWithoutAMarkHasNone() {
        // AXSLOT I after the tab was selected: "Running, zsh, Close Tab".
        let texts: [String?] = ["Running, zsh", "Close Tab"]
        #expect(AttentionMark.pill(texts) == nil)
        #expect(!TerminalText.pillHasMark(texts))
    }

    @Test func aTileThatNeedsYou() {
        // AXSLOT M: the in-sync tile's value after the bell.
        let state = V1RailTileState(value: "branch main, a terminal needs you")
        #expect(state.attention == .needsYou && state.hasAttentionMark && !state.isCurrent)
    }

    @Test func aTileWithTheOlderBellPartIsABellOnly() {
        let state = V1RailTileState(value: "current project, branch main, terminal bell rang")
        #expect(state.attention == .bell)
    }

    @Test func aClearedTileHasNoMark() {
        let state = V1RailTileState(value: "current project, branch main")
        #expect(state.attention == nil && !state.hasAttentionMark)
    }

    // MARK: Maximized terminal (N, O)

    private static let window = CGRect(x: 100, y: 100, width: 1200, height: 800)
    /// Maximized beside the 52 pt collapsed rail, under a 40 pt title row.
    private static let maximizedTerminal = CGRect(x: 152, y: 170, width: 1140, height: 720)
    /// The bottom panel of the normal layout.
    private static let bottomTerminal = CGRect(x: 364, y: 600, width: 930, height: 290)

    @Test func maximizedBesideTheCollapsedRail() {
        let layout = MaximizedLayout(
            terminal: Self.maximizedTerminal, window: Self.window, railShown: true, railToggleShown: false
        )
        #expect(layout.isMaximized && layout.railKeptCollapsed)
    }

    @Test func maximizedInAWindowWithoutRail() {
        let layout = MaximizedLayout(
            terminal: Self.maximizedTerminal, window: Self.window, railShown: false, railToggleShown: false
        )
        #expect(layout.isMaximized)
    }

    @Test func aRailWithItsToggleIsNotMaximized() {
        // The terminal covers the window but the rail still offers Expand / Collapse: not the maximized state.
        let layout = MaximizedLayout(
            terminal: Self.maximizedTerminal, window: Self.window, railShown: true, railToggleShown: true
        )
        #expect(!layout.isMaximized)
    }

    @Test func theBottomPanelIsNotMaximized() {
        let layout = MaximizedLayout(
            terminal: Self.bottomTerminal, window: Self.window, railShown: true, railToggleShown: false
        )
        #expect(!layout.isMaximized)
    }

    @Test func noTerminalOrNoWindowIsNotMaximized() {
        #expect(!MaximizedLayout(terminal: nil, window: Self.window, railShown: true, railToggleShown: false)
            .isMaximized)
        let noWindow = MaximizedLayout(
            terminal: Self.maximizedTerminal, window: nil, railShown: false, railToggleShown: false
        )
        #expect(!noWindow.isMaximized)
    }

    /// HARNESS2 run 1 (20261130-1103 N): the maximized terminal beside the collapsed rail covers 0.79 of the whole
    /// window, 0.83 of the area right of the rail column.
    @Test func runOneReadingIsMaximizedRightOfTheRail() {
        let window = CGRect(x: 206, y: 107, width: 1100, height: 728)
        let terminal = CGRect(x: 306, y: 164, width: 976, height: 651)
        let rail = CGRect(x: 206, y: 147, width: 52, height: 688)
        #expect(!MaximizedLayout(terminal: terminal, window: window, railShown: true, railToggleShown: false)
            .isMaximized)
        let layout = MaximizedLayout(
            terminal: terminal, window: window, railShown: true, railToggleShown: false, railFrame: rail
        )
        #expect(layout.isMaximized)
        let bottom = CGRect(x: 306, y: 560, width: 976, height: 255)
        #expect(!MaximizedLayout(
            terminal: bottom,
            window: window,
            railShown: true,
            railToggleShown: false,
            railFrame: rail
        ).isMaximized)
    }
}
