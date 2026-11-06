import CoreGraphics
@testable import Kite
import Testing

/// The editor strip's layout: `TerminalTabStripLayout` with no New Tab width — tabs share the whole strip, then
/// scroll at their minimum width.
struct EditorTabStripLayoutTests {
    private func layout(available: CGFloat, count: Int) -> TerminalTabStripLayout {
        TerminalTabStripLayout(
            available: available,
            count: count,
            minimumTabWidth: Layout.editorTabMinWidth.base,
            maximumTabWidth: Layout.editorTabMaxWidth.base,
            newTabWidth: Layout.editorTabStripNewTabWidth
        )
    }

    @Test func fewTabsKeepTheirMaximumWidth() {
        let layout = layout(available: 1000, count: 3)
        #expect(!layout.tabsOverflow)
        #expect(layout.tabMaximumWidth == Layout.editorTabMaxWidth.base)
    }

    @Test func tabsShrinkEquallyBeforeOverflowing() {
        let count = 5
        let available = Layout.editorTabMinWidth.base * CGFloat(count) + 50
        let layout = layout(available: available, count: count)
        #expect(!layout.tabsOverflow)
        #expect(layout.tabMaximumWidth == available / CGFloat(count))
    }

    /// No width is kept for a "+": exactly `count × minimum` still fits.
    @Test func exactlyTheMinimumWidthFitsWithoutAPlusButton() {
        let count = 4
        let layout = layout(available: Layout.editorTabMinWidth.base * CGFloat(count), count: count)
        #expect(!layout.tabsOverflow)
        #expect(layout.tabMaximumWidth == Layout.editorTabMinWidth.base)
    }

    @Test func moreTabsThanFitScrollAtTheMinimumWidth() {
        let count = 4
        let layout = layout(available: Layout.editorTabMinWidth.base * CGFloat(count) - 1, count: count)
        #expect(layout.tabsOverflow)
        #expect(layout.tabMaximumWidth == Layout.editorTabMinWidth.base)
    }

    @Test func noTabsNeverOverflow() {
        #expect(!layout(available: 0, count: 0).tabsOverflow)
    }
}
