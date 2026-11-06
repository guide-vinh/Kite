/// How a `DiffLinesView` draws (a value; the App builds it from Settings, the theme and the text size).
public struct DiffViewConfiguration: Sendable, Equatable {
    /// PostScript or family name of the code font; `nil` (or an unknown name) uses the system monospaced font.
    public var fontName: String?
    public var fontSize: Double
    public var tabWidth: Int
    public var metrics: DiffMetrics
    public var syntax: SyntaxPalette
    public var colors: DiffPalette

    public init(
        fontName: String?,
        fontSize: Double,
        tabWidth: Int,
        metrics: DiffMetrics,
        syntax: SyntaxPalette,
        colors: DiffPalette
    ) {
        self.fontName = fontName
        self.fontSize = fontSize
        self.tabWidth = max(1, tabWidth)
        self.metrics = metrics
        self.syntax = syntax
        self.colors = colors
    }
}
