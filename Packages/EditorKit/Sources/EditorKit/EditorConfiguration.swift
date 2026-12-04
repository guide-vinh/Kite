/// How a `CodeEditorView` shows and edits its buffer (a value; the App builds it from Settings and the theme).
public struct EditorConfiguration: Sendable, Equatable {
    /// PostScript or family name of the font; `nil` (or an unknown name) uses the system monospaced font.
    public var fontName: String?
    public var fontSize: Double
    /// Columns per tab stop and per indentation level (at least 1).
    public var tabWidth: Int
    /// `true` inserts spaces for Tab, `false` a tab character, `nil` detects it from the document's indentation.
    public var insertsSpacesForTab: Bool?
    /// Soft wrap at the view's width; off by default (horizontal scrolling).
    public var wrapsLines: Bool
    /// `false` still allows selection, copy and find.
    public var isEditable: Bool
    public var language: SyntaxLanguage
    public var palette: SyntaxPalette
    /// `false` turns syntax coloring off (e.g. for huge read-only files); text uses the palette's foreground.
    public var highlightsSyntax: Bool
    /// Draws faint marks for spaces (a middle dot) and tabs (an arrow); the text itself is not changed.
    public var showsWhitespace: Bool
    /// Typing an opening bracket or quote inserts its closer (`AutoClosePairs`); off by default here, the App turns it
    /// on from its setting.
    public var autoClosesBrackets: Bool
    /// The named pasteboard Copy, Cut and Paste use; `nil`: the general pasteboard (the App's live-check copy passes
    /// its own, so a live check never touches the person's clipboard).
    public var pasteboardName: String?

    public init(
        fontName: String? = nil,
        fontSize: Double,
        tabWidth: Int,
        insertsSpacesForTab: Bool? = nil,
        wrapsLines: Bool = false,
        isEditable: Bool = true,
        language: SyntaxLanguage,
        palette: SyntaxPalette,
        highlightsSyntax: Bool = true,
        showsWhitespace: Bool = false,
        autoClosesBrackets: Bool = false,
        pasteboardName: String? = nil
    ) {
        self.fontName = fontName
        self.fontSize = fontSize
        self.tabWidth = max(1, tabWidth)
        self.insertsSpacesForTab = insertsSpacesForTab
        self.wrapsLines = wrapsLines
        self.isEditable = isEditable
        self.language = language
        self.palette = palette
        self.highlightsSyntax = highlightsSyntax
        self.showsWhitespace = showsWhitespace
        self.autoClosesBrackets = autoClosesBrackets
        self.pasteboardName = pasteboardName
    }
}
