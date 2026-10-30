import AppKit
@testable import Kite
import SwiftUI
import Testing

/// `Palette` is a value per theme: its colours come from that theme's assets, and the environment default is the
/// default theme (so views hosted without a window root, and the existing snapshots, draw Kite Sky).
@MainActor
struct PaletteThemeTests {
    private func resolved(_ color: Color, _ appearance: NSAppearance.Name) throws -> RGBA {
        try AppearanceColorResolver.resolve(NSColor(color), in: appearance)
    }

    @Test(arguments: [NSAppearance.Name.aqua, .darkAqua])
    func paletteColoursAreTheThemesAssets(appearance: NSAppearance.Name) throws {
        for theme in ThemeID.allCases {
            let palette = Palette(theme: theme)
            let pairs: [(Color, ColorAssetName)] = [
                (palette.label, .label), (palette.contentBackground, .contentBackground),
                (palette.sidebarTint, .sidebarTint), (palette.terminalBackground, .terminalBackground),
                (palette.accent, .accentColor), (palette.statusBadgeText(.added), .statusAddedText),
            ]
            for (color, name) in pairs {
                let expected = try AppearanceColorResolver.asset(name, theme: theme, in: appearance)
                #expect(try resolved(color, appearance) == expected, "\(theme) \(name.rawValue)")
            }
        }
    }

    /// Switching the theme changes the colours views draw (a token resolved for two themes differs).
    @Test(arguments: [NSAppearance.Name.aqua, .darkAqua])
    func changingTheThemeChangesThePaletteColours(appearance: NSAppearance.Name) throws {
        let kiteSky = Palette(theme: .kiteSky)
        let graphite = Palette(theme: .graphite)
        #expect(kiteSky != graphite)
        #expect(try resolved(kiteSky.contentBackground, appearance) != resolved(graphite.contentBackground, appearance))
        #expect(try resolved(kiteSky.accent, appearance) != resolved(graphite.accent, appearance))
    }

    @Test func environmentDefaultIsTheDefaultTheme() {
        #expect(EnvironmentValues().palette == Palette(theme: AppSettings.appTheme.defaultValue))
        #expect(EnvironmentValues().palette.theme == .kiteSky)
    }

    /// The accent follows the theme (it was the global `Color.accentColor` before themes).
    @Test func accentIsTheThemesAccentAsset() throws {
        let accent = try resolved(Palette(theme: .highContrast).accent, .aqua)
        #expect(try accent == AppearanceColorResolver.asset(.accentColor, theme: .highContrast, in: .aqua))
    }
}
