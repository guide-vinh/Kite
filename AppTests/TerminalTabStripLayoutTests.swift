import CoreGraphics
@testable import Kite
import Testing

/// Where the New Tab ("+") button goes: inline right after the last tab while the tabs fit next to it, pinned at the
/// tab area's trailing edge (tabs scroll) once they overflow. Widths: tab 120–220, "+" 36.
struct TerminalTabStripLayoutTests {
    private func layout(available: CGFloat, count: Int) -> TerminalTabStripLayout {
        TerminalTabStripLayout(
            available: available,
            count: count,
            minimumTabWidth: 120,
            maximumTabWidth: 220,
            newTabWidth: 36
        )
    }

    @Test func noTabsNeverOverflow() {
        let result = layout(available: 800, count: 0)
        #expect(!result.tabsOverflow)
        #expect(result.tabMaximumWidth == 220)
    }

    @Test func oneTabFitsInlineAtTheMaximum() {
        let result = layout(available: 800, count: 1)
        #expect(!result.tabsOverflow)
        #expect(result.tabMaximumWidth == 220)
    }

    @Test func tabsFillingTheAreaExactlyStillFit() {
        // 36 + 5 × 120 = 636: five minimum-width tabs and the "+" exactly fill the area.
        let result = layout(available: 636, count: 5)
        #expect(!result.tabsOverflow)
        #expect(result.tabMaximumWidth == 120)
    }

    @Test func oneMoreTabThanFitsOverflows() {
        let result = layout(available: 636, count: 6)
        #expect(result.tabsOverflow)
        #expect(result.tabMaximumWidth == 120)
    }

    @Test func newTabWidthIsReservedInTheInlineMaximum() {
        // 4 tabs share 636 − 36 = 600 → 150 each (not 636 / 4 = 159).
        let result = layout(available: 636, count: 4)
        #expect(!result.tabsOverflow)
        #expect(result.tabMaximumWidth == 150)
        // Without the reservation 4 × 120 = 480 would fit 500; with it (464 left) they overflow.
        #expect(layout(available: 500, count: 4).tabsOverflow)
    }

    @Test func zeroOrNegativeWidthOverflowsAnyTab() {
        for available: CGFloat in [0, -50, 20] {
            let result = layout(available: available, count: 1)
            #expect(result.tabsOverflow)
            #expect(result.tabMaximumWidth == 120)
            #expect(!layout(available: available, count: 0).tabsOverflow)
        }
    }

    @Test func defaultsAreTheLayoutTokens() {
        let available = Layout.iconButtonSize.base + Layout.terminalPillSpacing.base + 3 * Layout.terminalTabMinWidth
            .base
        #expect(!TerminalTabStripLayout(available: available, count: 3).tabsOverflow)
        #expect(TerminalTabStripLayout(available: available, count: 4).tabsOverflow)
        #expect(TerminalTabStripLayout(available: 10000, count: 1).tabMaximumWidth == Layout.terminalTabMaxWidth.base)
    }

    /// Pills stand 2 pt apart: the gaps come out of the pills' share, so three minimum pills need two gaps more.
    @Test func spacingBetweenTabsIsReserved() {
        let tight = 36 + 3 * 120 as CGFloat
        let spaced = { (available: CGFloat) in
            TerminalTabStripLayout(
                available: available, count: 3, minimumTabWidth: 120, maximumTabWidth: 220, newTabWidth: 36, spacing: 2
            )
        }
        #expect(spaced(tight).tabsOverflow)
        #expect(!spaced(tight + 4).tabsOverflow)
        #expect(spaced(tight + 4).tabMaximumWidth == 120)
    }
}
