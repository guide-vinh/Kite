import AppKit
import CoreKit
@testable import Kite
import Testing

/// Round 3 item 4: every theme's terminal palette carries the find bar's level-3 card colours (Kite's own engine draws
/// its bar with them): `ContentBackground` fill, `PanelStroke` edge, `ChipShadow` contact and `OverlayShadow` ambient
/// shadows and the `SecondaryLabel` match count, resolved for the appearance. The field's text stays the system
/// `labelColor`; both are measured on the card fill.
@MainActor
struct TerminalFindBarThemeTests {
    private static func rgba(_ color: TerminalColor) -> RGBA {
        RGBA(red: color.red, green: color.green, blue: color.blue, alpha: color.alpha)
    }

    private static func appearance(_ scope: ContrastScope) throws -> NSAppearance {
        try #require(NSAppearance(named: scope.appearance))
    }

    @Test(.tags(.rendering), .runsRendering, arguments: ContrastScope.all)
    func paletteCarriesTheCardColours(scope: ContrastScope) throws {
        let theme = try KiteTheme.terminalTheme(for: scope.theme, appearance: Self.appearance(scope))
        let card = try #require(theme.findBar)
        let pairs: [(TerminalColor, ColorAssetName)] = [
            (card.fill, .contentBackground), (card.stroke, .panelStroke),
            (card.contactShadow, .chipShadow), (card.ambientShadow, .overlayShadow),
            (card.secondaryText, .secondaryLabel),
        ]
        for (color, asset) in pairs {
            let expected = try UIContrastBackdrops.asset(asset, scope)
            let actual = Self.rgba(color)
            let close = abs(actual.red - expected.red) <= PixelProbe.tolerance
                && abs(actual.green - expected.green) <= PixelProbe.tolerance
                && abs(actual.blue - expected.blue) <= PixelProbe.tolerance
                && abs(actual.alpha - expected.alpha) <= PixelProbe.tolerance
            #expect(close, "\(scope) \(asset.rawValue): \(actual) vs \(expected)")
        }
    }

    @Test(arguments: ContrastScope.all)
    func barTextIsReadableOnTheCard(scope: ContrastScope) throws {
        let fill = try UIContrastBackdrops.asset(.contentBackground, scope)
        let label = try UIContrastBackdrops.system(.labelColor, scope)
        let secondary = try UIContrastBackdrops.asset(.secondaryLabel, scope)
        let labelRatio = WCAGContrast.ratio(foreground: label, layers: [fill])
        let secondaryRatio = WCAGContrast.ratio(foreground: secondary, layers: [fill])
        #expect(labelRatio >= WCAGContrast.text, "\(scope) label \(WCAGContrast.format(labelRatio))")
        #expect(secondaryRatio >= WCAGContrast.text, "\(scope) count \(WCAGContrast.format(secondaryRatio))")
    }
}
