import TerminalCore

/// The drawn colours of a style (TE-REN-07/11): resolved through the palette, then inverse swaps foreground and
/// background, then dim moves the drawn foreground `dimForegroundFraction` toward the drawn background
/// [design choice: dim applies to what is actually drawn, so inverse + dim stays legible]. The underline uses the
/// SGR 58 colour, or the drawn foreground when it is the default.
struct TerminalCellColors: Sendable, Equatable {
    let foreground: TerminalRGB
    let background: TerminalRGB
    let underline: TerminalRGB

    init(style: TerminalStyle, palette: TerminalPalette) {
        var foreground = palette.resolve(style.foreground, role: .foreground)
        var background = palette.resolve(style.background, role: .background)
        if style.attributes.contains(.inverse) {
            swap(&foreground, &background)
        }
        if style.attributes.contains(.dim) {
            foreground = foreground.blended(
                toward: background, fraction: TerminalRenderLayout.dimForegroundFraction
            )
        }
        self.foreground = foreground
        self.background = background
        underline = style.underlineColor == .default
            ? foreground
            : palette.resolve(style.underlineColor, role: .underline)
    }
}
