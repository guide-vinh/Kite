import AppKit
import CoreKit
import EditorKit
import SwiftUI

/// The one mapping from a theme to the editor's colors. Its only inputs are the appearance's CoreKit
/// `TerminalTheme` (every theme provides one) and that appearance, for the two shared asset colors below; so the
/// editor follows any future theme without changes here.
///
/// | Editor | Source |
/// |---|---|
/// | background, gutter background | terminal background |
/// | foreground, punctuation, current line number | terminal foreground |
/// | selection | terminal selection |
/// | insertion point | terminal cursor |
/// | keyword | ANSI magenta |
/// | string | ANSI green |
/// | number | ANSI yellow |
/// | type | ANSI cyan |
/// | function | ANSI blue |
/// | comment, line numbers | `SecondaryLabel` asset (muted; ≥ 4.5:1, see `EditorContrastPairs`) |
/// | current line band | `AccentSoft` asset (translucent accent) |
///
/// The ANSI slots are tuned for ≥ 7:1 on the terminal background; the contrast guard asserts every role ≥ 4.5:1 on
/// the background AND on the current-line band, in light and dark.
enum EditorPaletteMapping {
    /// The palette for `colorScheme` (Kite Sky in light, Kite Night in dark).
    static func palette(for colorScheme: ColorScheme) -> SyntaxPalette {
        let name: NSAppearance.Name = colorScheme == .dark ? .darkAqua : .aqua
        let appearance = NSAppearance(named: name) ?? NSAppearance.currentDrawing()
        return palette(theme: KiteTheme.terminalTheme(for: appearance), appearance: appearance)
    }

    /// The palette from `theme`, with the asset colors resolved under `appearance`.
    static func palette(theme: TerminalTheme, appearance: NSAppearance) -> SyntaxPalette {
        let muted = resolve(.secondaryLabel, in: appearance, fallback: theme.foreground)
        let ansi = theme.ansi
        return SyntaxPalette(
            background: theme.background,
            foreground: theme.foreground,
            selection: theme.selection,
            currentLine: resolve(.accentSoft, in: appearance, fallback: theme.selection),
            lineNumber: muted,
            lineNumberCurrent: theme.foreground,
            gutterBackground: theme.background,
            insertionPoint: theme.cursor,
            keyword: ansi.magenta,
            string: ansi.green,
            comment: muted,
            number: ansi.yellow,
            type: ansi.cyan,
            function: ansi.blue,
            punctuation: theme.foreground
        )
    }

    /// The asset `name` resolved under `appearance`, in sRGB.
    private static func resolve(
        _ name: ColorAssetName,
        in appearance: NSAppearance,
        fallback: TerminalColor
    ) -> TerminalColor {
        var resolved: TerminalColor?
        appearance.performAsCurrentDrawingAppearance {
            guard let srgb = KiteTheme.nsColor(name).usingColorSpace(.sRGB) else {
                return
            }
            resolved = TerminalColor(
                red: Double(srgb.redComponent),
                green: Double(srgb.greenComponent),
                blue: Double(srgb.blueComponent),
                alpha: Double(srgb.alphaComponent)
            )
        }
        // Catalog colors are sRGB, so `resolved` is always set; the fallback only guards the conversion.
        return resolved ?? fallback
    }
}
