import AppKit
import EditorKit
@testable import Kite
import Testing

/// The editor's text pairs: every syntax role, the plain foreground and both line-number colors, each on the editor
/// background, on the current-line band (the translucent band over the background) and on the selection (translucent
/// over the background), from the real `EditorPaletteMapping` in every app theme, light and dark
/// (`ContrastScope.all`). Line numbers are drawn on the gutter background, measured as well. The insertion point is a
/// non-text mark (≥ 3:1 on the background and on the current-line band).
@MainActor
enum EditorContrastPairs {
    /// WCAG AA for normal text.
    static let threshold = WCAGContrast.text
    /// The insertion point (non-text).
    static let insertionPointThreshold = WCAGContrast.nonText

    /// The text threshold in `scope`: High Contrast's design target is 7:1 (its text target), every other theme 4.5:1.
    static func threshold(in scope: ContrastScope) -> Double {
        scope.theme == .highContrast ? WCAGContrast.highContrastText : threshold
    }

    static func palette(in scope: ContrastScope) throws -> SyntaxPalette {
        let resolved = try #require(NSAppearance(named: scope.appearance))
        return EditorPaletteMapping.palette(theme: scope.theme, appearance: resolved)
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

    /// The surfaces text is drawn on: the background, the current-line band and the selection over it, the gutter.
    static func surfaces(of palette: SyntaxPalette) -> [(name: String, layers: [RGBA])] {
        let background = AppearanceColorResolver.rgba(palette.background)
        return [
            ("background", [background]),
            ("current line", [background, AppearanceColorResolver.rgba(palette.currentLine)]),
            ("selection", [background, AppearanceColorResolver.rgba(palette.selection)]),
            ("gutter", [AppearanceColorResolver.rgba(palette.gutterBackground)]),
        ]
    }

    /// Every measured text pair in `scope`: (description, ratio).
    static func ratios(in scope: ContrastScope) throws -> [(name: String, ratio: Double)] {
        let palette = try palette(in: scope)
        var ratios: [(String, Double)] = []
        for (surfaceName, layers) in surfaces(of: palette) {
            for (name, color) in foregrounds(of: palette) {
                ratios.append(("\(name) on \(surfaceName)", WCAGContrast.ratio(foreground: color, layers: layers)))
            }
        }
        return ratios
    }

    /// The insertion point on the background and on the current-line band in `scope`: (description, ratio).
    static func insertionPointRatios(in scope: ContrastScope) throws -> [(name: String, ratio: Double)] {
        let palette = try palette(in: scope)
        let caret = AppearanceColorResolver.rgba(palette.insertionPoint)
        return surfaces(of: palette).prefix(2).map { surface in
            ("insertion point on \(surface.name)", WCAGContrast.ratio(foreground: caret, layers: surface.layers))
        }
    }
}
