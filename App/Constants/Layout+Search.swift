import CoreGraphics

/// Sizes of the level-3 popup cards (Floating Glass spec §2 "Popups", handoff item 9): Search Everywhere, Quick Open,
/// Recent Files and Go to Line share the card (`QuickOpenCard`); Find in Files uses its chrome at its own size.
extension Layout {
    // MARK: Popup card (Quick Open, Recent Files, Go to Line, Search Everywhere)

    /// Width of the card (spec: 640).
    static let quickOpenWidth: ScalableLength = 640
    /// The card's top edge below the window's top edge (spec: 120).
    static let popupTopFromWindowTop: CGFloat = 120
    /// Gap between the title-bar row and the card: the overlay starts under the row, so the card's top sits
    /// `popupTopFromWindowTop` below the window's top edge.
    static let quickOpenTopInset: CGFloat = popupTopFromWindowTop - titlebarRowHeight
    /// Height of the card's query field row (spec: 50).
    static let quickOpenFieldHeight: ScalableLength = 50
    /// Point size of the query field's text and of its magnifying glass (spec: 17).
    static let quickOpenFieldFontSize: CGFloat = 17
    /// Height of one result row (name and folder on one line; spec: 36).
    static let quickOpenRowHeight: ScalableLength = 36
    /// Rows visible before the result list scrolls.
    static let quickOpenVisibleRows: CGFloat = 10
    /// Command History rows the card keeps visible when it moves up from a short terminal panel
    /// (`CommandHistoryCardGeometry`, UX2-06).
    static let commandHistoryMinimumVisibleRows: CGFloat = 3
    /// Height of the "Indexing…" / "No matches" line under the field.
    static let quickOpenMessageHeight: ScalableLength = 40
    /// Side inset of a result row's rounded plate inside the card.
    static let popupRowInset: ScalableLength = 8
    /// Side padding of a result row's content (the plate's inset plus the same again inside it).
    static let popupRowContentInset: ScalableLength = 16
    /// The icon plate of a result row (spec: 24, radius `Layout.Radius.row`).
    static let popupIconPlateSize: ScalableLength = 24
    /// Opacity of the white icon plate on the selected row (spec §9: white @ 0.20).
    static let popupSelectedPlateOpacity: Double = 0.20
    /// Height of the key cap footer (spec: 34).
    static let popupFooterHeight: ScalableLength = 34
    /// Space between two hints of the footer.
    static let popupFooterHintGap: ScalableLength = 16
    /// The card's scale when it starts to appear (spec §8: 0.98 → 1; no scale with Reduce Motion).
    static let popupAppearScale: CGFloat = 0.98
    /// Space kept between the card and the window's left and right edges: the card narrows when the window is
    /// narrower than the card plus this on each side (`PopupGeometry.cardWidth`); below the card,
    /// `findPopupVerticalWindowMargin` is kept.
    static let popupHorizontalWindowMargin: CGFloat = 16

    // MARK: Search Everywhere (the Quick Open card with tabs)

    /// Height of the tab bar (All / Files / Actions / Settings) under the field.
    static let searchEverywhereTabBarHeight: ScalableLength = 30
    /// Height of one scope chip in that bar (round 3: 22, radius `Layout.Radius.chip`).
    static let searchEverywhereScopeHeight: ScalableLength = 22
    /// Height of a kind's header row in the All tab.
    static let searchEverywhereSectionHeaderHeight: ScalableLength = 24
    /// Opacity of a disabled action's row (dimmed; it cannot run).
    static let searchEverywhereDisabledOpacity: Double = 0.45

    // MARK: Find in Files

    /// Height of one result line row.
    static let findResultRowHeight: ScalableLength = 22
    /// Height of one file header row.
    static let findFileRowHeight: ScalableLength = 26
    /// Width of the line-number column of a result row.
    static let findLineNumberWidth: ScalableLength = 34
    /// Width and height of an option toggle (case / whole word / regex).
    static let findOptionToggleSize: ScalableLength = 22
    /// Indent of a result line under its file header.
    static let findResultIndent: ScalableLength = 20
}
