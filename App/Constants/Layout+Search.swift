import CoreGraphics

/// Sizes of Quick Open (the overlay card) and Find in Files (the sidebar's Search segment).
extension Layout {
    // MARK: Quick Open

    /// Width of the Quick Open card (Xcode's Open Quickly is about this wide).
    static let quickOpenWidth: CGFloat = 560
    /// Gap between the window's top edge and the card: just under the title-bar row.
    static let quickOpenTopInset: CGFloat = 56
    /// Height of the card's query field row.
    static let quickOpenFieldHeight: CGFloat = 44
    /// Point size of the query field's text.
    static let quickOpenFieldFontSize: CGFloat = 18
    /// Height of one result row (name and folder on one line).
    static let quickOpenRowHeight: CGFloat = 30
    /// Rows visible before the result list scrolls.
    static let quickOpenVisibleRows: CGFloat = 10
    /// Height of the "Indexing…" / "No matches" line under the field.
    static let quickOpenMessageHeight: CGFloat = 40
    /// Corner radius of the card.
    static let quickOpenCornerRadius: CGFloat = 12
    /// Shadow radius of the card.
    static let quickOpenShadowRadius: CGFloat = 18
    /// Shadow opacity of the card.
    static let quickOpenShadowOpacity: Double = 0.25
    /// Opacity of the dimming layer behind the card (click on it dismisses).
    static let quickOpenScrimOpacity: Double = 0.08

    // MARK: Search Everywhere (the Quick Open card with tabs)

    /// Height of the tab bar (All / Files / Actions / Settings) under the field.
    static let searchEverywhereTabBarHeight: CGFloat = 30
    /// Height of a kind's header row in the All tab.
    static let searchEverywhereSectionHeaderHeight: CGFloat = 24
    /// Opacity of a disabled action's row (dimmed; it cannot run).
    static let searchEverywhereDisabledOpacity: Double = 0.45

    // MARK: Find in Files

    /// Width of the sidebar's Search segment (a magnifying glass): narrow, so Files and "Changes (n)" keep room for
    /// their labels at the narrowest sidebar.
    static let sidebarSearchSegmentWidth: CGFloat = 34
    /// Height of one result line row.
    static let findResultRowHeight: CGFloat = 22
    /// Height of one file header row.
    static let findFileRowHeight: CGFloat = 26
    /// Width of the line-number column of a result row.
    static let findLineNumberWidth: CGFloat = 34
    /// Width and height of an option toggle (case / whole word / regex).
    static let findOptionToggleSize: CGFloat = 22
    /// Indent of a result line under its file header.
    static let findResultIndent: CGFloat = 20
}
