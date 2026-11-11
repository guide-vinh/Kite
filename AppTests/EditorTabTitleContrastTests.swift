import AppKit
@testable import Kite
import SwiftUI
import Testing

/// Brief 43 Peer 5 item 7: an editor tab's title reaches the theme's text minimum in every theme and appearance, in
/// the key window AND in a window that is not key, on each plate of the tab band. Before the fix `EditorTabButton`
/// faded its whole content with `InactiveWindowDimming.tab` (0.4 unselected, 0.6 selected), as the terminal pills did
/// (Peer 1's A2 cause); now the title takes `TerminalPillTitleLook` (full opacity) and only the glyph, the diff tag
/// and the dot / close button dim. Threshold as `TerminalPillTitleContrastTests`: `WCAGContrast.text` 4.5:1, High
/// Contrast `highContrastText` 7:1. Plates as `FloatingGlassContrastPairs` ("tab band", "tab band+hover").
@MainActor
struct EditorTabTitleContrastTests {
    private typealias Surface = UIContrastBackdrops

    /// A plate a tab's title sits on: the unselected chip on the band, hovered, and the raised selected chip.
    private struct Plate {
        let name: String
        let isSelected: Bool
        let layers: [ColorAssetName]
    }

    private static let plates = [
        Plate(name: "unselected on tab band", isSelected: false, layers: [.tabStripBackground]),
        Plate(name: "hovered", isSelected: false, layers: [.tabStripBackground, ChipSurface.band.hoverFill]),
        Plate(name: "selected chip", isSelected: true, layers: [.tabStripBackground, .chipFill]),
    ]

    private static let windowStates: [ControlActiveState] = [.key, .active, .inactive]

    private func threshold(_ scope: ContrastScope) -> Double {
        scope.theme == .highContrast ? WCAGContrast.highContrastText : WCAGContrast.text
    }

    private func asset(_ look: TerminalPillTitleLook) -> ColorAssetName {
        switch look {
        case .label: .label
        case .secondaryLabel: .secondaryLabel
        }
    }

    @Test(arguments: ContrastScope.all)
    func titleMeetsTheTextMinimumInEveryWindowState(scope: ContrastScope) throws {
        for plate in Self.plates {
            for state in Self.windowStates {
                let look = TerminalPillTitleLook.resolve(isSelected: plate.isSelected, controlActiveState: state)
                var foreground = try Surface.asset(asset(look), scope)
                foreground.alpha *= look.opacity
                let layers = try plate.layers.map { try Surface.asset($0, scope) }
                let ratio = WCAGContrast.ratio(foreground: foreground, layers: layers)
                #expect(ratio >= threshold(scope), "\(plate.name), \(state) [\(scope)]: \(ratio)")
            }
        }
    }

    /// For the record (the report's "before" numbers): the old titles, faded with the whole chip in a window that is
    /// not key. The unselected one fails the minimum in every scope on the band, which is why the title no longer dims.
    @Test(arguments: ContrastScope.all)
    func theOldDimmedTitleFailedTheMinimum(scope: ContrastScope) throws {
        var old = try Surface.asset(.secondaryLabel, scope)
        old.alpha *= InactiveWindowDimming.tab(isSelected: false).opacity(in: .inactive)
        let ratio = try WCAGContrast.ratio(foreground: old, layers: [Surface.asset(.tabStripBackground, scope)])
        #expect(ratio < threshold(scope), "[\(scope)]: \(ratio)")
    }
}
