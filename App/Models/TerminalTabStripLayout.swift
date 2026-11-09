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

    /// The defaults are the Medium text size's metrics; the terminal header passes its scaled ones (`UIScale`).
    /// - Parameters:
    ///   - available: the width for the tabs plus the "+" (the header minus its insets).
    ///   - count: the number of tabs.
    ///   - newTabWidth: the room the buttons after the tabs take (the terminal's "+" and New AI Session, each with
    ///     its gap), or the editor band's own "+" width.
    ///   - spacing: the gap between two tabs (chips and pills stand apart; it comes out of the tabs' share).
    init(
        available: CGFloat,
        count: Int,
        minimumTabWidth: CGFloat = Layout.terminalTabMinWidth.base,
        maximumTabWidth: CGFloat = Layout.terminalTabMaxWidth.base,
        newTabWidth: CGFloat = Layout.terminalHeaderButtonsWidth.base,
        spacing: CGFloat = 0
    ) {
        let gaps = spacing * CGFloat(max(0, count - 1))
        let tabsWidth = max(0, available - newTabWidth - gaps)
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
