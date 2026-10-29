import CoreKit
@testable import Kite
import Testing

/// Kite Light / Kite Dark: every color is readable on its own background. Fix colors, never thresholds.
struct TerminalPaletteContrastTests {
    typealias Pairs = TerminalContrastPairs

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
        let ratio = Pairs.dimRatio(Pairs.dark.foreground, on: Pairs.dark)
        #expect(ratio >= WCAGContrast.text, "dark dim fg: \(ratio)")
    }

    /// SwiftTerm 1.19.0 limit (open item for the Supervisor): SGR 2 is a fixed 50 % blend toward the background
    /// (`AppleTerminalView.swift:894`, `MacExtensions.swift:43`), so on a light background no dim text can reach
    /// 4.5:1 — even black dims to mid grey. Light asserts the non-text / large-text floor instead and that the
    /// default foreground is near-black, i.e. within reach of the ceiling. Not a lowered threshold: 4.5 is
    /// unreachable here.
    @Test func lightDimTextIsBoundedBySwiftTermsFixedBlend() {
        let light = Pairs.light
        let ceiling = Pairs.dimCeiling(on: light)
        #expect(ceiling < WCAGContrast.text)
        let ratio = Pairs.dimRatio(light.foreground, on: light)
        #expect(ratio >= WCAGContrast.nonText, "light dim fg: \(ratio)")
        #expect(ratio <= ceiling)
        #expect(ceiling - ratio < Self.lightDimHeadroom, "light dim fg \(ratio) is far from the ceiling \(ceiling)")
    }

    /// The light default foreground is near-black, so its dim stays this close to the best possible dim.
    private static let lightDimHeadroom = 0.25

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
