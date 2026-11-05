import CoreKit
import Foundation
import TerminalCore
@testable import TerminalKit
import Testing

/// CoreKit theme → `TerminalPalette` and the drawn colours of styles (TE-REN-07).
@MainActor
struct TerminalRenderColorsTests {
    @Test(arguments: KiteSkyTheme.Variant.allCases)
    func themeMapsToThePalette(variant: KiteSkyTheme.Variant) throws {
        let theme = try KiteSkyTheme.theme(variant)
        let palette = TerminalRenderColors(theme: theme).palette
        let red = TerminalRenderColors.rgb(theme.ansi.red)
        #expect(palette.resolve(.indexed(1), role: .foreground) == red)
        // Cube: 196 = 16 + 36·5 → full red; greys: 244 = 232 + 12 → 8 + 10·12.
        #expect(palette.resolve(.indexed(196), role: .foreground) == TerminalRGB(red: 255, green: 0, blue: 0))
        #expect(palette.resolve(.indexed(244), role: .foreground) == TerminalRGB(red: 128, green: 128, blue: 128))
        #expect(
            palette.resolve(.rgb(red: 1, green: 2, blue: 3), role: .foreground)
                == TerminalRGB(red: 1, green: 2, blue: 3)
        )
        #expect(palette.resolve(.default, role: .background) == TerminalRenderColors.rgb(theme.background))
        #expect(palette.resolve(.default, role: .foreground) == TerminalRenderColors.rgb(theme.foreground))
    }

    @Test func tokensRoundToTheNearestByte() {
        let color = CoreKit.TerminalColor(red: 0.5, green: 1, blue: 0)
        #expect(TerminalRenderColors.rgb(color) == TerminalRGB(red: 128, green: 255, blue: 0))
    }

    @Test func inverseSwapsAndDimBlendsTowardTheDrawnBackground() throws {
        let palette = try TerminalRenderColors(theme: KiteSkyTheme.theme(.light)).palette
        let inverse = TerminalCellColors(style: TerminalStyle(attributes: .inverse), palette: palette)
        #expect(inverse.foreground == palette.background)
        #expect(inverse.background == palette.foreground)
        let dim = TerminalCellColors(style: TerminalStyle(attributes: .dim), palette: palette)
        let expected = palette.foreground.blended(
            toward: palette.background, fraction: TerminalRenderLayout.dimForegroundFraction
        )
        #expect(dim.foreground == expected)
        #expect(dim.foreground != palette.foreground)
    }

    @Test func underlineUsesSGR58OrTheForeground() throws {
        let palette = try TerminalRenderColors(theme: KiteSkyTheme.theme(.dark)).palette
        let plain = TerminalCellColors(style: TerminalStyle(foreground: .indexed(2)), palette: palette)
        #expect(plain.underline == plain.foreground)
        let coloured = TerminalCellColors(
            style: TerminalStyle(foreground: .indexed(2), underlineColor: .indexed(196)), palette: palette
        )
        #expect(coloured.underline == TerminalRGB(red: 255, green: 0, blue: 0))
    }

    @Test func themeChangeRepaintsEveryRow() throws {
        let engine = TerminalEngine(columns: 20, rows: 5)
        let view = try RenderTestSupport.view(engine: engine, size: CGSize(width: 300, height: 200))
        view.renderNextFrame()
        engine.feed(Array("\u{1B}7\u{1B}[2;1Hx\u{1B}8".utf8))
        view.renderNextFrame()
        #expect(view.lastInvalidatedRects != [view.bounds])
        let dark = try KiteSkyTheme.theme(.dark)
        view.apply(theme: dark)
        #expect(view.lastInvalidatedRects == [view.bounds])
        #expect(view.renderer.colors == TerminalRenderColors(theme: dark))
    }
}
