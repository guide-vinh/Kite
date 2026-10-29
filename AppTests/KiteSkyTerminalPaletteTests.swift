import CoreKit
@testable import Kite
import Testing

/// The terminal theme is exactly the round-4 "B Kite Sky" (light) / "B Kite Night" (dark) table
/// (`docs/slp/reviews/design-ui.md`), except two minimal contrast adjustments recorded in the ui-kite-sky report:
/// the Kite Sky cursor #1877D2 → #1873CC (cursor text 4.27 → 4.51) and the Kite Night foreground
/// #DDE8F3 → #E1EBF5 (dim text 4.42 → 4.52).
struct KiteSkyTerminalPaletteTests {
    private struct Expected {
        let foreground: UInt32
        let background: UInt32
        let cursor: UInt32
        let selection: UInt32
        let selectionAlpha: UInt32
        let ansi: [UInt32]
    }

    private static let kiteSky = Expected(
        foreground: 0x17263A, background: 0xF4F8FC, cursor: 0x1873CC, selection: 0x1877D2, selectionAlpha: 0x29,
        ansi: [
            0x292C34, 0x97231B, 0x175B2E, 0x6B4906, 0x114F97, 0x792B93, 0x0E5763, 0x4A4F5A,
            0x3D414A, 0xAA0E0E, 0x0E6223, 0x6B5000, 0x045793, 0x8F1B9A, 0x055E61, 0x50555E,
        ]
    )

    private static let kiteNight = Expected(
        foreground: 0xE1EBF5, background: 0x0F1A28, cursor: 0x4AA6F0, selection: 0x4AA6F0, selectionAlpha: 0x3D,
        ansi: [
            0x9CA5B4, 0xEB8B84, 0x48BA6E, 0xD69B23, 0x6BA9EF, 0xCB8FDF, 0x3BB4C6, 0xCED2D8,
            0xA4ACB8, 0xF8ADAA, 0x6DD58C, 0xEDB91D, 0x83C8F8, 0xE8ACED, 0x45D3D7, 0xE8EAEC,
        ]
    )

    /// `color` as 0xRRGGBB (components are already quantized to 8 bits by `KiteTheme`).
    private func hex(_ color: TerminalColor) -> UInt32 {
        let channels = [color.red, color.green, color.blue].map { UInt32(($0 * 255).rounded()) }
        return channels[0] << 16 | channels[1] << 8 | channels[2]
    }

    private func check(_ theme: TerminalTheme, _ expected: Expected, _ name: String) {
        #expect(hex(theme.foreground) == expected.foreground, "\(name) foreground")
        #expect(hex(theme.background) == expected.background, "\(name) background")
        #expect(hex(theme.cursor) == expected.cursor, "\(name) cursor")
        #expect(hex(theme.selection) == expected.selection, "\(name) selection")
        #expect(UInt32((theme.selection.alpha * 255).rounded()) == expected.selectionAlpha, "\(name) selection alpha")
        #expect(theme.ansi.colors.map(hex) == expected.ansi, "\(name) ANSI")
    }

    @Test func lightIsKiteSky() {
        check(TerminalContrastPairs.light, Self.kiteSky, "Kite Sky")
    }

    @Test func darkIsKiteNight() {
        check(TerminalContrastPairs.dark, Self.kiteNight, "Kite Night")
    }
}
