import CoreGraphics
@testable import Kite
import Testing

/// UX2-01: the sidebar gives way so the main area (the terminal) keeps its width; it never goes below its own
/// minimum nor above its maximum.
struct SidebarWidthRuleTests {
    private let rule = SidebarWidthRule(minimum: 220, maximum: 480, mainPreferred: 660)

    @Test func aWideSplitAllowsUpToTheMaximum() {
        #expect(rule.range(available: 1400) == 220 ... 480)
        #expect(rule.width(stored: 300, available: 1400) == 300)
        #expect(rule.width(stored: 600, available: 1400) == 480)
    }

    @Test func theSidebarGivesWayBeforeTheMainAreaDropsBelowItsTerminalWidth() {
        // 1000 available: the main area keeps 660, so the sidebar may be at most 340.
        #expect(rule.range(available: 1000) == 220 ... 340)
        #expect(rule.width(stored: 400, available: 1000) == 340)
        #expect(rule.width(stored: 260, available: 1000) == 260)
    }

    @Test func belowTheRuleTheSidebarStaysAtItsMinimum() {
        // 668 available (the 720 pt minimum window less the collapsed rail): only the minimum is left.
        #expect(rule.range(available: 668) == 220 ... 220)
        #expect(rule.width(stored: 260, available: 668) == 220)
        #expect(rule.width(stored: 100, available: 668) == 220)
    }

    @Test func theDefaultsGiveTheMainAreaItsTerminalWidthAtTheDefaultWindow() {
        let medium = SidebarWidthRule(
            minimum: CGFloat(Layout.sidebarMinimumWidth(at: .medium)),
            maximum: CGFloat(Layout.sidebarMaxWidth),
            mainPreferred: CGFloat(Layout.mainAreaTerminalWidth)
        )
        let available = Layout.windowDefaultWidth - Layout.projectRailCollapsedWidth(at: .medium)
        let width = medium.width(stored: CGFloat(Layout.sidebarDefaultWidth), available: available)
        #expect(width == CGFloat(Layout.sidebarDefaultWidth), "the default sidebar is untouched at 1100 pt")
        #expect(available - width >= CGFloat(Layout.mainAreaTerminalWidth))
    }
}
