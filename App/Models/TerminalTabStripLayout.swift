import CoreGraphics

/// Where the terminal strip's New Tab ("+") button goes, decided from the width left of the branch accessory.
/// While the tabs fit (each at least `minimumTabWidth`, next to the "+"), "+" sits inline right after the last tab and
/// the tabs share `available - newTabWidth` (see `TerminalTabWidth`). Once they overflow, the tabs scroll at their
/// minimum width and "+" is pinned at the trailing edge of the tab area, so it never scrolls out of view.
struct TerminalTabStripLayout: Equatable {
    /// `true` when the tabs no longer fit next to the "+" and must scroll.
    let tabsOverflow: Bool
    /// The widest a tab may be in this layout.
    let tabMaximumWidth: CGFloat

    /// - Parameters:
    ///   - available: the width for the tabs plus the "+" (the strip minus the branch accessory).
    ///   - count: the number of tabs.
    init(
        available: CGFloat,
        count: Int,
        minimumTabWidth: CGFloat = Layout.terminalTabMinWidth,
        maximumTabWidth: CGFloat = Layout.terminalTabMaxWidth,
        newTabWidth: CGFloat = Layout.terminalNewTabButtonWidth
    ) {
        let tabsWidth = max(0, available - newTabWidth)
        let overflows = count > 0 && CGFloat(count) * minimumTabWidth > tabsWidth
        tabsOverflow = overflows
        tabMaximumWidth = overflows
            ? minimumTabWidth
            : TerminalTabWidth.maximumWidth(
                available: tabsWidth,
                count: count,
                minimum: minimumTabWidth,
                maximum: maximumTabWidth
            )
    }
}
