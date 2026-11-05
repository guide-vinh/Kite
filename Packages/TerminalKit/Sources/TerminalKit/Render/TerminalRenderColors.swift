import CoreKit
import TerminalCore

/// The theme as the renderer uses it (TE-REN-07): a `TerminalPalette` (16 ANSI + default fg/bg; the 256-colour
/// cube, greys and truecolor by formula) and the cursor colour. Built from CoreKit's `TerminalTheme`.
struct TerminalRenderColors: Sendable, Equatable {
    let palette: TerminalPalette
    let cursor: TerminalRGB

    init(theme: TerminalTheme) {
        palette = TerminalPalette(
            ansi: theme.ansi.colors.map(Self.rgb),
            foreground: Self.rgb(theme.foreground),
            background: Self.rgb(theme.background)
        )
        cursor = Self.rgb(theme.cursor)
    }

    /// A theme colour (components 0…1) as 8-bit RGB, rounded; alpha is dropped (terminal colours are opaque).
    static func rgb(_ color: CoreKit.TerminalColor) -> TerminalRGB {
        TerminalRGB(red: channel(color.red), green: channel(color.green), blue: channel(color.blue))
    }

    private static func channel(_ value: Double) -> UInt8 {
        UInt8((value * TerminalRGB.channelMax).rounded())
    }

    static func == (lhs: TerminalRenderColors, rhs: TerminalRenderColors) -> Bool {
        lhs.cursor == rhs.cursor && lhs.palette.ansi == rhs.palette.ansi
            && lhs.palette.foreground == rhs.palette.foreground && lhs.palette.background == rhs.palette.background
    }
}
