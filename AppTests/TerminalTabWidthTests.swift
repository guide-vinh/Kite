import CoreGraphics
@testable import Kite
import Testing

/// Tabs are natural-width up to a maximum and only shrink (equally) when the strip runs out of space. Replaces the
/// round-1 "share the strip equally" rule (Supervisor override, Fix round 2 addition 5).
struct TerminalTabWidthTests {
    @Test func oneTabIsCappedAtTheMaximumInsteadOfSpanningTheStrip() {
        #expect(TerminalTabWidth.maximumWidth(available: 824, count: 1, minimum: 120, maximum: 220) == 220)
    }

    @Test func fewTabsKeepTheMaximumCap() {
        #expect(TerminalTabWidth.maximumWidth(available: 825, count: 3, minimum: 120, maximum: 220) == 220)
    }

    @Test func tabsShrinkEquallyWhenSpaceRunsOut() {
        #expect(TerminalTabWidth.maximumWidth(available: 600, count: 4, minimum: 120, maximum: 220) == 150)
    }

    @Test func tabsNeverGetNarrowerThanTheMinimum() {
        #expect(TerminalTabWidth.maximumWidth(available: 600, count: 10, minimum: 120, maximum: 220) == 120)
    }

    @Test func noTabsOrNoSpaceGiveTheMaximum() {
        #expect(TerminalTabWidth.maximumWidth(available: 600, count: 0, minimum: 120, maximum: 220) == 220)
        #expect(TerminalTabWidth.maximumWidth(available: 0, count: 2, minimum: 120, maximum: 220) == 220)
    }

    @Test func defaultsAreTheLayoutTokens() {
        #expect(TerminalTabWidth.maximumWidth(available: 10, count: 1) == Layout.terminalTabMinWidth.base)
        #expect(TerminalTabWidth.maximumWidth(available: 10000, count: 1) == Layout.terminalTabMaxWidth.base)
    }
}
