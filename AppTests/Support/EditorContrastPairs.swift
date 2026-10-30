import AppKit
import EditorKit
@testable import Kite
import Testing

/// The editor's text pairs: every syntax role, the plain foreground and both line-number colors, each on the editor
/// background AND on the current-line band (the translucent band over the background), from the real
/// `EditorPaletteMapping` in light and dark. Line numbers are drawn on the gutter background, measured as well.
@MainActor
enum EditorContrastPairs {
    /// WCAG AA for normal text.
    static let threshold = 4.5

    static func palette(in appearance: NSAppearance.Name) throws -> SyntaxPalette {
        let resolved = try #require(NSAppearance(named: appearance))
        return EditorPaletteMapping.palette(theme: KiteTheme.terminalTheme(for: resolved), appearance: resolved)
    }

    /// The foregrounds that must reach the threshold, by name.
    static func foregrounds(of palette: SyntaxPalette) -> [(name: String, color: RGBA)] {
        let roles = SyntaxTokenRole.allCases.map { role in
            ("syntax \(role)", AppearanceColorResolver.rgba(palette.color(for: role)))
        }
        return roles + [
            ("foreground", AppearanceColorResolver.rgba(palette.foreground)),
            ("line number", AppearanceColorResolver.rgba(palette.lineNumber)),
            ("current line number", AppearanceColorResolver.rgba(palette.lineNumberCurrent)),
        ]
    }

    /// The surfaces text is drawn on: the background, the current-line band over it, and the gutter.
    static func surfaces(of palette: SyntaxPalette) -> [(name: String, layers: [RGBA])] {
        let background = AppearanceColorResolver.rgba(palette.background)
        return [
            ("background", [background]),
            ("current line", [background, AppearanceColorResolver.rgba(palette.currentLine)]),
            ("gutter", [AppearanceColorResolver.rgba(palette.gutterBackground)]),
        ]
    }

    /// Every measured pair for `appearance`: (description, ratio).
    static func ratios(in appearance: NSAppearance.Name) throws -> [(name: String, ratio: Double)] {
        let palette = try palette(in: appearance)
        var ratios: [(String, Double)] = []
        for (surfaceName, layers) in surfaces(of: palette) {
            for (name, color) in foregrounds(of: palette) {
                ratios.append(("\(name) on \(surfaceName)", WCAGContrast.ratio(foreground: color, layers: layers)))
            }
        }
        return ratios
    }
}
