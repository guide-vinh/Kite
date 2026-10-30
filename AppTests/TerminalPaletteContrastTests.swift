import CoreKit
@testable import Kite
import Testing

/// Every theme's terminal palette, light and dark: every color is readable on its own background. Fix colors, never
/// thresholds.
@MainActor
struct TerminalPaletteContrastTests {
    typealias Pairs = TerminalContrastPairs

    @Test func everyThemeHasALightAndADarkPalette() {
        #expect(Pairs.themes.count == ThemeID.allCases.count * 2)
    }

    @Test func defaultForegroundReachesSevenToOne() {
        for (name, theme) in Pairs.themes {
            let ratio = Pairs.ratio(theme.foreground, on: theme)
            #expect(ratio >= WCAGContrast.terminalDefault, "\(name): \(ratio)")
        }
    }

    @Test func everyANSIColorReachesTextContrast() {
        for (name, theme) in Pairs.themes {
            for (index, slot) in Pairs.slotNames.enumerated() {
                let ratio = Pairs.ratio(theme.ansi.colors[index], on: theme)
                #expect(ratio >= WCAGContrast.text, "\(name) \(slot): \(ratio)")
            }
        }
    }

    @Test func selectedTextAndCursorTextStayReadable() {
        for (name, theme) in Pairs.themes {
            #expect(Pairs.selectionRatio(theme) >= WCAGContrast.text, "\(name) selection")
            #expect(Pairs.cursorTextRatio(theme) >= WCAGContrast.text, "\(name) cursor text")
            #expect(Pairs.ratio(theme.cursor, on: theme) >= WCAGContrast.nonText, "\(name) cursor")
        }
    }

    @Test func dimDefaultForegroundReachesTextContrastInDark() {
        for (name, theme) in Pairs.darkThemes {
            let ratio = Pairs.dimRatio(theme.foreground, on: theme)
            #expect(ratio >= WCAGContrast.text, "\(name) dim fg: \(ratio)")
        }
    }

    /// SwiftTerm 1.19.0 limit: SGR 2 is a fixed 50 % blend toward the background (`AppleTerminalView.swift:894`,
    /// `MacExtensions.swift:43`), so on a light background no dim text can reach 4.5:1 — even black dims to mid
    /// grey. The user approved ≥ 3.0 for dim text on the light terminal (DECISIONS 2026-10-29); this is that
    /// exception and nothing else, applied to every theme's light palette.
    @Test func lightDimTextMeetsTheApprovedException() {
        for (name, light) in Pairs.lightThemes {
            let ceiling = Pairs.dimCeiling(on: light)
            #expect(ceiling < WCAGContrast.text, "\(name) ceiling: \(ceiling)")
            let ratio = Pairs.dimRatio(light.foreground, on: light)
            #expect(ratio >= WCAGContrast.lightDimText, "\(name) dim fg: \(ratio)")
            #expect(ratio <= ceiling, "\(name)")
        }
    }

    /// Every ANSI slot reaches 7:1 on its background in every theme, as `themes.json` solved it.
    @Test func everyANSIColorReachesSevenToOne() {
        for (name, theme) in Pairs.themes {
            for (index, slot) in Pairs.slotNames.enumerated() {
                let ratio = Pairs.ratio(theme.ansi.colors[index], on: theme)
                #expect(ratio >= WCAGContrast.terminalDefault, "\(name) \(slot): \(ratio)")
            }
        }
    }

    @Test func dimANSIColorsAreTheFixedBlend() {
        for (name, theme) in Pairs.themes {
            for (index, slot) in Pairs.slotNames.enumerated() {
                let ratio = Pairs.dimRatio(theme.ansi.colors[index], on: theme)
                #expect(ratio > 1, "\(name) \(slot) dim is invisible")
                #expect(ratio <= Pairs.dimCeiling(on: theme) + 0.001)
                #expect(ratio < Pairs.ratio(theme.ansi.colors[index], on: theme))
            }
        }
    }
}
