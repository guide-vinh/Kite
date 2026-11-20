/// Text of the menu bar's AI sessions panel (step 51). All follow the UI text size (`.uiFont(_:)`).
extension Typography {
    /// A session row's title (the tab's title).
    static let menuBarRowTitle = FontToken(size: TypeRamp.body, weight: .medium)
    /// A session row's state line ("Working · 2 min").
    static let menuBarRowDetail = FontToken(size: TypeRamp.secondary)
    /// A footer item's title.
    static let menuBarFooterItem = FontToken(size: TypeRamp.body)
    /// The hint under a disabled footer item, and the empty state.
    static let menuBarNote = FontToken(size: TypeRamp.secondary)
    /// A footer item's symbol.
    static let menuBarFooterGlyph = FontToken.glyph(Layout.menuBarFooterGlyphSize)
}
