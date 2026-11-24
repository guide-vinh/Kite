import CoreKit

/// The font, colors and cursor the host picks for a terminal. Read from `TerminalEmbedHost.appearance` at each start;
/// later changes are pushed with `TerminalSurface.apply(_:)`.
public struct TerminalAppearance: Sendable, Equatable {
    /// The font's name; a font that is not installed falls back to the monospaced system font.
    public var fontName: String
    /// The font size in points.
    public var fontSize: Double
    /// The terminal colors; `nil` keeps the engine's defaults.
    public var theme: TerminalTheme?
    /// The cursor's shape and blink.
    public var cursor: TerminalCursorSetting

    /// An appearance with `fontName` at `fontSize` points; the engine's colors and the default cursor unless given.
    public init(
        fontName: String, fontSize: Double, theme: TerminalTheme? = nil, cursor: TerminalCursorSetting = .default
    ) {
        self.fontName = fontName
        self.fontSize = fontSize
        self.theme = theme
        self.cursor = cursor
    }
}
