import CoreKit
import TerminalCore

/// The theme as the renderer uses it (TE-REN-07): a `TerminalPalette` (16 ANSI + default fg/bg; the 256-colour
/// cube, greys and truecolor by formula) and the cursor colour. Built from CoreKit's `TerminalTheme`, or from the
/// default colours alone when there is no theme.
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

    /// Colours without a theme (T10 fix round A-1): no ANSI entries, so `TerminalPalette` draws indices 0–15 in the
    /// default `foreground` (its documented fallback); the cube, greys and truecolor still resolve by formula.
    init(foreground: TerminalRGB, background: TerminalRGB, cursor: TerminalRGB) {
        palette = TerminalPalette(ansi: [], foreground: foreground, background: background)
        self.cursor = cursor
    }

    /// The colours OSC 10, 11 and 12 report: the default foreground and background and the cursor.
    var reportColors: TerminalReportColors {
        TerminalReportColors(foreground: palette.foreground, background: palette.background, cursor: cursor)
    }

    /// The palette drawn while DECSCNM (reverse video) is set: default foreground and background swapped, the 16
    /// ANSI entries (and so every explicit SGR colour) unchanged, as xterm does.
    var reverseVideoPalette: TerminalPalette {
        TerminalPalette(ansi: palette.ansi, foreground: palette.background, background: palette.foreground)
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
