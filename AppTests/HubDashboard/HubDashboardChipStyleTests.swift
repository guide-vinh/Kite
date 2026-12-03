import AppKit
@testable import Kite
import Testing

/// HUBV2: every dashboard state chip meets WCAG AA (4.5:1) on every plate it sits on (the panel, the selected row's
/// raised plate, a decision card's sun fill), in every theme, light and dark. The mockup's dark Working chip on the
/// selected row measured 4.28:1; the chip's opaque base fixes it.
@MainActor
struct HubDashboardChipStyleTests {
    private static let states: [HubSupervisorState] = [
        .working(progress: nil), .needsYou, .idle, .blocked, .notOpen,
    ]

    @Test(arguments: ThemeID.allCases)
    func everyChipIsReadableOnEveryPlate(theme: ThemeID) throws {
        for (name, appearance) in AppearanceColorResolver.appearances {
            let resolve = { (asset: ColorAssetName) in
                try AppearanceColorResolver.resolve(KiteTheme.nsColor(asset, theme: theme), in: appearance)
            }
            let panel = try resolve(.contentBackground)
            let plates: [(String, [RGBA])] = try [
                ("panel", [panel]),
                ("selected row", [panel, resolve(.pressedFill)]),
                ("decision card", [panel, Self.faded(resolve(.sunFill), by: Layout.hubDashboardDecisionFillOpacity)]),
            ]
            for (plateName, plate) in plates {
                for state in Self.states {
                    let style = HubDashboardChipStyle(state)
                    let layers = try plate + [resolve(style.base), resolve(style.fill)]
                    let ratio = try WCAGContrast.ratio(foreground: resolve(style.text), layers: layers)
                    #expect(
                        ratio >= WCAGContrast.text,
                        "\(theme) \(name) \(plateName) \(state): \(WCAGContrast.format(ratio))"
                    )
                }
            }
        }
    }

    /// `color` at `opacity` times its alpha (SwiftUI's `.opacity` on the decision card's fill).
    private static func faded(_ color: RGBA, by opacity: CGFloat) -> RGBA {
        var faded = color
        faded.alpha *= Double(opacity)
        return faded
    }

    @Test func liveStatesUseTheSessionsBoardsColours() {
        #expect(HubDashboardChipStyle(.working(progress: 3)).fill == MenuBarChipStyle(.working(progress: nil)).fill)
        #expect(HubDashboardChipStyle(.blocked).text == MenuBarChipStyle(.error).text)
        #expect(HubDashboardChipStyle(.notOpen).isOutlined)
    }
}
