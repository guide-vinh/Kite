import AppKit
import CoreKit
import EditorKit
import SwiftUI

/// The one mapping from an app theme to the editor's colors. The editor follows the **app theme** (the window's
/// `\.palette`, `AppSettings.appTheme`), not the terminal-theme choice, and reads only that theme's editor and UI asset
/// colors, all resolved under one appearance: it never reads the terminal theme or its ANSI slots (ADR 0029).
///
/// | Editor | Source (asset of the app theme) |
/// |---|---|
/// | background, gutter background | `ContentBackground` |
/// | foreground, punctuation, current line number | `Label` |
/// | line numbers | `SecondaryLabel` |
/// | current line band | `AccentSoft` (translucent accent) |
/// | selection | `EditorSelection` (translucent accent) |
/// | insertion point | `AccentColor` |
/// | keyword | `SyntaxKeyword` |
/// | string | `SyntaxString` |
/// | type | `SyntaxType` |
/// | function | `SyntaxFunction` |
/// | number | `SyntaxNumber` |
/// | comment | `SyntaxComment` (muted, in the theme tint's hue) |
///
/// The contrast guard (`EditorContrastPairs`) asserts every text role ≥ 4.5:1 on the background, the current-line
/// band and the selection, and the insertion point ≥ 3:1, in every theme, light and dark.
enum EditorPaletteMapping {
    /// The palette of `theme` for `colorScheme`.
    static func palette(theme: ThemeID, colorScheme: ColorScheme) -> SyntaxPalette {
        let name: NSAppearance.Name = colorScheme == .dark ? .darkAqua : .aqua
        let appearance = NSAppearance(named: name) ?? NSAppearance.currentDrawing()
        return palette(theme: theme, appearance: appearance)
    }

    /// The palette of `theme` with every color resolved under `appearance`.
    static func palette(theme: ThemeID, appearance: NSAppearance) -> SyntaxPalette {
        var palette: SyntaxPalette?
        appearance.performAsCurrentDrawingAppearance {
            palette = makePalette(theme: theme)
        }
        // `performAsCurrentDrawingAppearance` runs its block synchronously, so `palette` is always set here.
        return palette ?? makePalette(theme: theme)
    }

    /// `theme`'s editor palette in the current drawing appearance.
    private static func makePalette(theme: ThemeID) -> SyntaxPalette {
        let color = { (name: ColorAssetName) in KiteTheme.terminalColor(name, theme: theme) }
        return SyntaxPalette(
            background: color(.contentBackground),
            foreground: color(.label),
            selection: color(.editorSelection),
            currentLine: color(.accentSoft),
            lineNumber: color(.secondaryLabel),
            lineNumberCurrent: color(.label),
            gutterBackground: color(.contentBackground),
            insertionPoint: color(.accentColor),
            keyword: color(.syntaxKeyword),
            string: color(.syntaxString),
            comment: color(.syntaxComment),
            number: color(.syntaxNumber),
            type: color(.syntaxType),
            function: color(.syntaxFunction),
            punctuation: color(.label)
        )
    }
}
