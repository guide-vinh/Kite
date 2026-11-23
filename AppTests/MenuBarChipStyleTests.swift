import AppKit
@testable import Kite
import Testing

/// Step 52: every state chip's text meets WCAG AA (4.5:1) on its fill over the panel's card, in every theme, light
/// and dark.
@MainActor
struct MenuBarChipStyleTests {
    private static let states: [MenuBarSessionState] = [
        .working(progress: nil), .needsYou(reason: nil), .idle, .error,
    ]

    @Test(arguments: ThemeID.allCases)
    func everyChipIsReadableInLightAndDark(theme: ThemeID) throws {
        for (name, appearance) in AppearanceColorResolver.appearances {
            let resolve = { (asset: ColorAssetName) in
                try AppearanceColorResolver.resolve(KiteTheme.nsColor(asset, theme: theme), in: appearance)
            }
            let card = try resolve(.contentBackground)
            for state in Self.states {
                let style = MenuBarChipStyle(state)
                let ratio = try WCAGContrast.ratio(foreground: resolve(style.text), layers: [card, resolve(style.fill)])
                #expect(ratio >= WCAGContrast.text, "\(theme) \(name) \(state): \(WCAGContrast.format(ratio))")
            }
        }
    }
}
