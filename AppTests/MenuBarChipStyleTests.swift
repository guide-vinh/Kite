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

    /// The quiet plate still shows on the card (Idle's was white on white in light mode: 1.0).
    private static let visiblePlate = 1.1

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
                let plate = try WCAGContrast.ratio(WCAGContrast.composite(resolve(style.fill), over: card), card)
                #expect(plate >= Self.visiblePlate, "\(theme) \(name) \(state) plate: \(WCAGContrast.format(plate))")
                #expect(ratio >= WCAGContrast.text, "\(theme) \(name) \(state): \(WCAGContrast.format(ratio))")
            }
        }
    }
}
