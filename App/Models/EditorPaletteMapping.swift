import AppKit
import CoreKit
import EditorKit
import SwiftUI

/// The one mapping from an app theme to the editor's colors. The editor follows the **app theme** (the window's
/// `\.palette`, `AppSettings.appTheme`), not the terminal-theme choice: its inputs are that theme's CoreKit
/// `TerminalTheme` (every theme provides one) and three of its asset colors, all resolved under one appearance, so the
/// editor follows any theme without changes here.
///
/// | Editor | Source (of the app theme) |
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
/// | comment | `EditorComment` asset (muted, tinted away from the foreground's hue) |
/// | line numbers | `SecondaryLabel` asset |
/// | current line band | `AccentSoft` asset (translucent accent) |
///
/// The contrast guard (`EditorContrastPairs`) asserts every role ≥ 4.5:1 on the background AND on the current-line
/// band, in every theme, light and dark.
enum EditorPaletteMapping {
    /// The palette of `theme` for `colorScheme`.
    static func palette(theme: ThemeID, colorScheme: ColorScheme) -> SyntaxPalette {
        let name: NSAppearance.Name = colorScheme == .dark ? .darkAqua : .aqua
        let appearance = NSAppearance(named: name) ?? NSAppearance.currentDrawing()
        return palette(theme: theme, appearance: appearance)
    }

    /// The palette of `theme` with every color resolved under `appearance`.
    static func palette(theme: ThemeID, appearance: NSAppearance) -> SyntaxPalette {
        palette(
            terminal: KiteTheme.terminalTheme(for: theme, appearance: appearance),
            theme: theme,
            appearance: appearance
        )
    }

    /// The palette from the terminal colors `terminal`, with `theme`'s asset colors resolved under `appearance`.
    static func palette(terminal: TerminalTheme, theme: ThemeID, appearance: NSAppearance) -> SyntaxPalette {
        let resolve = { (name: ColorAssetName, fallback: TerminalColor) in
            Self.resolve(name, theme: theme, in: appearance, fallback: fallback)
        }
        let ansi = terminal.ansi
        return SyntaxPalette(
            background: terminal.background,
            foreground: terminal.foreground,
            selection: terminal.selection,
            currentLine: resolve(.accentSoft, terminal.selection),
            lineNumber: resolve(.secondaryLabel, terminal.foreground),
            lineNumberCurrent: terminal.foreground,
            gutterBackground: terminal.background,
            insertionPoint: terminal.cursor,
            keyword: ansi.magenta,
            string: ansi.green,
            comment: resolve(.editorComment, terminal.foreground),
            number: ansi.yellow,
            type: ansi.cyan,
            function: ansi.blue,
            punctuation: terminal.foreground
        )
    }

    /// The asset `name` of `theme` resolved under `appearance`, in sRGB.
    private static func resolve(
        _ name: ColorAssetName,
        theme: ThemeID,
        in appearance: NSAppearance,
        fallback: TerminalColor
    ) -> TerminalColor {
        var resolved: TerminalColor?
        appearance.performAsCurrentDrawingAppearance {
            guard let srgb = KiteTheme.nsColor(name, theme: theme).usingColorSpace(.sRGB) else {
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
