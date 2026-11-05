import TerminalCore
import Testing

/// `TerminalPalette` (brief T6 item 1): the 16 theme slots, the 6×6×6 cube, the grey ramp, truecolor and the
/// defaults per role, from the xterm 256-colour formula.
struct PaletteTests {
    private static let theme: [TerminalRGB] = (0 ..< 16).map { TerminalRGB(red: UInt8($0), green: 100, blue: 200) }
    private static let foreground = TerminalRGB(red: 1, green: 2, blue: 3)
    private static let background = TerminalRGB(red: 4, green: 5, blue: 6)
    private let palette = TerminalPalette(ansi: theme, foreground: foreground, background: background)

    private static func rgb(_ red: UInt8, _ green: UInt8, _ blue: UInt8) -> TerminalRGB {
        TerminalRGB(red: red, green: green, blue: blue)
    }

    @Test func themeSlotsComeFromTheTheme() {
        for index in 0 ..< 16 {
            #expect(palette.resolve(.indexed(UInt8(index)), role: .foreground) == Self.theme[index])
            #expect(palette.resolve(.indexed(UInt8(index)), role: .background) == Self.theme[index])
        }
    }

    @Test(arguments: [
        (16, rgb(0, 0, 0)), (21, rgb(0, 0, 255)), (196, rgb(255, 0, 0)), (231, rgb(255, 255, 255)),
        (67, rgb(95, 135, 175)), (232, rgb(8, 8, 8)), (244, rgb(128, 128, 128)), (255, rgb(238, 238, 238)),
    ])
    func cubeAndGreysFollowTheXtermFormula(index: Int, expected: TerminalRGB) {
        #expect(palette.resolve(.indexed(UInt8(index)), role: .foreground) == expected)
    }

    @Test func truecolorIsUnchanged() {
        #expect(palette.resolve(.rgb(red: 255, green: 0, blue: 128), role: .background) == Self.rgb(255, 0, 128))
    }

    @Test func defaultResolvesPerRole() {
        #expect(palette.resolve(.default, role: .foreground) == Self.foreground)
        #expect(palette.resolve(.default, role: .background) == Self.background)
        #expect(palette.resolve(.default, role: .underline) == Self.foreground)
    }

    @Test func wrongSizedThemeDoesNotTrap() {
        let short = TerminalPalette(
            ansi: Array(Self.theme.prefix(3)),
            foreground: Self.foreground,
            background: Self.background
        )
        #expect(short.ansi.count == 16)
        #expect(short.resolve(.indexed(2), role: .foreground) == Self.theme[2])
        #expect(short.resolve(.indexed(15), role: .foreground) == Self.foreground)
        let long = TerminalPalette(
            ansi: Self.theme + Self.theme,
            foreground: Self.foreground,
            background: Self.background
        )
        #expect(long.ansi == Self.theme)
        let empty = TerminalPalette(ansi: [], foreground: Self.foreground, background: Self.background)
        #expect(empty.resolve(.indexed(0), role: .background) == Self.foreground)
    }
}
