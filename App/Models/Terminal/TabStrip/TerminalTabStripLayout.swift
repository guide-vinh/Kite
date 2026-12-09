import CoreGraphics

/// Where the terminal strip's New Tab ("+") button goes, decided from the width left of the branch accessory.
/// While the tabs fit (each at least `minimumTabWidth`, next to the "+"), "+" sits inline right after the last tab and
/// the tabs share `available - newTabWidth` (see `TerminalTabWidth`). Once they overflow, the tabs scroll at their
/// minimum width and "+" is pinned at the trailing edge of the tab area, so it never scrolls out of view.
/// The terminal header fits its pills to their titles (step 50 W5, `init(available:naturalWidths:…)`): a pill is its
/// natural width within `tabMinimumWidth ... tabMaximumWidth`, and the strip overflows only once the pills, each
/// shrunk to at most `minimumTabWidth`, no longer fit.
struct TerminalTabStripLayout: Equatable {
    /// `true` when the tabs no longer fit next to the "+" and must scroll.
    let tabsOverflow: Bool
    /// The widest a tab may be in this layout.
    let tabMaximumWidth: CGFloat
    /// The narrowest a tab may be (a short title is not padded beyond it).
    let tabMinimumWidth: CGFloat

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
        tabMinimumWidth = minimumTabWidth
        tabMaximumWidth = overflows
            ? minimumTabWidth
            : TerminalTabWidth.maximumWidth(
                available: tabsWidth,
                count: count,
                minimum: minimumTabWidth,
                maximum: maximumTabWidth
            )
    }

    /// Pills fitted to their titles (step 50 W5): each tab's `naturalWidths` entry is its title, marks and close
    /// button with the pill's insets. The tabs overflow once, each at most `minimumTabWidth` (and at least `floor`),
    /// they no longer fit; until then the longer titles share the room left by the shorter ones
    /// (`TerminalTabWidth.cap`). With every natural width at least `maximumTabWidth` and `floor` equal to
    /// `minimumTabWidth`, this is `init(available:count:…)`.
    init(
        available: CGFloat,
        naturalWidths: [CGFloat],
        floor: CGFloat,
        minimumTabWidth: CGFloat,
        maximumTabWidth: CGFloat,
        newTabWidth: CGFloat,
        spacing: CGFloat
    ) {
        let count = naturalWidths.count
        let tabsWidth = max(0, available - newTabWidth - spacing * CGFloat(max(0, count - 1)))
        let shrunk = naturalWidths.reduce(0) { $0 + max(floor, min(minimumTabWidth, $1)) }
        let overflows = count > 0 && shrunk > tabsWidth
        tabsOverflow = overflows
        tabMinimumWidth = floor
        tabMaximumWidth = overflows
            ? minimumTabWidth
            : TerminalTabWidth.cap(
                naturalWidths: naturalWidths, available: tabsWidth, floor: floor, minimum: minimumTabWidth,
                maximum: maximumTabWidth
            )
    }

    /// The width of a tab whose natural width is `natural`: kept within `tabMinimumWidth ... tabMaximumWidth`.
    func width(ofNatural natural: CGFloat) -> CGFloat {
        max(tabMinimumWidth, min(tabMaximumWidth, natural))
    }
}
