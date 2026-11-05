import Foundation

/// How a cell is drawn (ADR 0031 D4/D5, TE-SEQ-22): colours as written (resolved at render time by
/// `TerminalPalette`), the underline style and colour, and the on/off attributes. Cells hold an interned id of one
/// (`TerminalCell.styleID`, see `TerminalStyleTable`); scrollback lines hold the values.
public struct TerminalStyle: Sendable, Hashable {
    public var foreground: TerminalColor
    public var background: TerminalColor
    /// SGR 58/59; `.default` draws the underline in the foreground colour.
    public var underlineColor: TerminalColor
    public var underline: TerminalUnderlineStyle
    public var attributes: TerminalStyleAttributes

    public init(
        foreground: TerminalColor = .default,
        background: TerminalColor = .default,
        underlineColor: TerminalColor = .default,
        underline: TerminalUnderlineStyle = .none,
        attributes: TerminalStyleAttributes = []
    ) {
        self.foreground = foreground
        self.background = background
        self.underlineColor = underlineColor
        self.underline = underline
        self.attributes = attributes
    }

    /// Default colours, no underline, no attributes (SGR 0).
    public static let `default` = TerminalStyle()

    /// The style of cells blanked by an erase, insert, delete or scroll (background-colour erase, xterm): only
    /// this style's background, everything else default.
    var eraseStyle: TerminalStyle {
        TerminalStyle(background: background)
    }
}
