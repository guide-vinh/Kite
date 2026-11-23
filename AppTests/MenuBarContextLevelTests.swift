import AppKit
@testable import Kite
import Testing

/// Step 52 review: the context bar warns as the window fills. The thresholds map to the three levels, and the warning
/// and critical fills stand out from the panel's card (WCAG non-text 3:1) in every theme, light and dark.
@MainActor
struct MenuBarContextLevelTests {
    @Test(arguments: [
        (0.0, MenuBarContextLevel.normal), (0.62, .normal), (0.799, .normal),
        (0.8, .warning), (0.91, .warning), (0.949, .warning),
        (0.95, .critical), (0.97, .critical), (1.0, .critical),
    ])
    func theThresholdsPickTheLevel(fraction: Double, level: MenuBarContextLevel) {
        #expect(MenuBarContextLevel(fraction: fraction) == level)
    }

    @Test func eachLevelHasItsOwnColour() {
        #expect(MenuBarContextLevel.normal.fill == .accentColor)
        #expect(Set(MenuBarContextLevel.allCases.map(\.fill)).count == MenuBarContextLevel.allCases.count)
    }

    @Test(arguments: ThemeID.allCases)
    func theWarningFillsStandOutInLightAndDark(theme: ThemeID) throws {
        for (name, appearance) in AppearanceColorResolver.appearances {
            let resolve = { (asset: ColorAssetName) in
                try AppearanceColorResolver.resolve(KiteTheme.nsColor(asset, theme: theme), in: appearance)
            }
            let card = try resolve(.contentBackground)
            for level in [MenuBarContextLevel.warning, .critical] {
                let ratio = try WCAGContrast.ratio(foreground: resolve(level.fill), layers: [card])
                #expect(ratio >= WCAGContrast.nonText, "\(theme) \(name) \(level): \(WCAGContrast.format(ratio))")
            }
        }
    }
}
