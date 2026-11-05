@testable import CoreKit
import Foundation
import Testing

struct TerminalThemeTests {
    private static func gray(_ index: Int) -> TerminalColor {
        TerminalColor(red: Double(index) / 16, green: 0, blue: 0)
    }

    private static func indexedPalette() -> TerminalANSIPalette {
        TerminalANSIPalette(
            black: gray(0), red: gray(1), green: gray(2), yellow: gray(3),
            blue: gray(4), magenta: gray(5), cyan: gray(6), white: gray(7),
            brightBlack: gray(8), brightRed: gray(9), brightGreen: gray(10), brightYellow: gray(11),
            brightBlue: gray(12), brightMagenta: gray(13), brightCyan: gray(14), brightWhite: gray(15)
        )
    }

    @Test func rgbInitializerSplitsChannels() {
        let color = TerminalColor(rgb: 0x1877D2, alpha: 0.2)
        #expect(color.red == 0x18 / 255.0)
        #expect(color.green == 0x77 / 255.0)
        #expect(color.blue == 0xD2 / 255.0)
        #expect(color.alpha == 0.2)
    }

    @Test func componentsAreClamped() {
        let color = TerminalColor(red: -1, green: 2, blue: 0.5, alpha: 3)
        #expect(color == TerminalColor(red: 0, green: 1, blue: 0.5, alpha: 1))
    }

    @Test func paletteListsSixteenColorsInANSIOrder() {
        let colors = Self.indexedPalette().colors
        #expect(colors.count == 16)
        #expect(colors == (0 ..< 16).map(Self.gray))
    }

    @Test func themesCompareEveryField() {
        let white = TerminalColor(rgb: 0xFFFFFF)
        let black = TerminalColor(rgb: 0x000000)
        let theme = TerminalTheme(
            foreground: black, background: white, cursor: black, selection: black, ansi: Self.indexedPalette()
        )
        let otherCursor = TerminalTheme(
            foreground: black, background: white, cursor: white, selection: black, ansi: Self.indexedPalette()
        )
        #expect(theme == theme)
        #expect(theme != otherCursor)
    }

    /// Round 3: the find bar's card colours are optional (nil by default) and part of the theme's equality.
    @Test func findBarColoursDefaultToNilAndCompare() {
        let white = TerminalColor(rgb: 0xFFFFFF)
        let black = TerminalColor(rgb: 0x000000)
        let plain = TerminalTheme(
            foreground: black, background: white, cursor: black, selection: black, ansi: Self.indexedPalette()
        )
        #expect(plain.findBar == nil)
        let card = TerminalFindBarColors(
            fill: white, stroke: TerminalColor(rgb: 0x000000, alpha: 0.1),
            contactShadow: TerminalColor(rgb: 0x000000, alpha: 0.08),
            ambientShadow: TerminalColor(rgb: 0x000000, alpha: 0.2), secondaryText: black
        )
        let carded = TerminalTheme(
            foreground: black, background: white, cursor: black, selection: black, ansi: Self.indexedPalette(),
            findBar: card
        )
        #expect(carded.findBar == card)
        #expect(carded != plain)
    }

    @Test func configurationThemeDefaultsToNil() {
        let configuration = TerminalConfiguration(
            workingDirectory: FileManager.default.temporaryDirectory,
            shellEnvironment: ShellEnvironment(shell: nil, variables: [:], source: .loginShell),
            fontName: "font-name",
            fontSize: 12
        )
        #expect(configuration.theme == nil)
    }
}
