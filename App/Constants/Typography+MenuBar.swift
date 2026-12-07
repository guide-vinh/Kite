/// Text of the menu bar's AI sessions panel (steps 51, 52). All follow the UI text size (`.uiFont(_:)`).
extension Typography {
    /// A session row's title (the tab's title).
    static let menuBarRowTitle = FontToken(size: TypeRamp.body, weight: .medium)
    /// A session row's branch, time and context line ("62% · 124k/200k · Opus 5.5 · Running Bash").
    static let menuBarRowDetail = FontToken(size: TypeRamp.secondary)
    /// A session row's state chip ("Needs you").
    static let menuBarChip = FontToken(size: TypeRamp.caption, weight: .semibold)
    /// A session row's near-the-window warning, glyph and text ("Context nearly full", G6): the context line's size,
    /// heavier.
    static let menuBarNearWindow = FontToken(size: TypeRamp.secondary, weight: .semibold)
    /// Codex's mark in a session row: its glyph is wider than Claude Code's sparkle, and must stay inside the
    /// "working" ring.
    static let menuBarCodexMark = FontToken.glyph(Layout.menuBarCodexGlyphSize)
    /// A footer item's title.
    static let menuBarFooterItem = FontToken(size: TypeRamp.body)
    /// The hint under a disabled footer item, and the empty state.
    static let menuBarNote = FontToken(size: TypeRamp.secondary)
    /// A footer item's symbol.
    static let menuBarFooterGlyph = FontToken.glyph(Layout.menuBarFooterGlyphSize)
}
