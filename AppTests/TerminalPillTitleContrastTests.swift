import AppKit
@testable import Kite
import SwiftUI
import Testing

/// Brief 43 A2: a terminal pill's title reaches the theme's text minimum in every theme and appearance, in the key
/// window AND in a window that is not key, on each plate it sits on. Threshold: the one the app's other text pairs use
/// (`FloatingGlassContrastPairs.Pair.threshold`, `WCAGContrast.text` 4.5:1, High Contrast `highContrastText` 7:1).
/// The colour measured is the one the pill draws: `TerminalPillTitleLook`'s role at its opacity. Before the fix the
/// title faded with the pill to `InactiveWindowDimming.tab` (0.4 unselected), well under 4.5:1.
@MainActor
struct TerminalPillTitleContrastTests {
    private typealias Surface = UIContrastBackdrops

    /// A plate a pill's title sits on: the unselected pill on the panel, hovered, and the selected chip.
    private struct Plate {
        let name: String
        let isSelected: Bool
        let layers: [ColorAssetName]
    }

    private static let plates = [
        Plate(name: "unselected on terminal panel", isSelected: false, layers: [.terminalBackground]),
        Plate(name: "hovered", isSelected: false, layers: [.terminalBackground, .tabStripBackground]),
        Plate(name: "selected chip", isSelected: true, layers: [.chipFill]),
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

    /// The unselected title is exactly the theme's secondary text (no extra opacity); the selected one is `Label` in
    /// the key window and steps down to secondary text in a window that is not key.
    @Test func rolesPerState() {
        for state in Self.windowStates {
            #expect(TerminalPillTitleLook.resolve(isSelected: false, controlActiveState: state) == .secondaryLabel)
        }
        #expect(TerminalPillTitleLook.resolve(isSelected: true, controlActiveState: .key) == .label)
        #expect(TerminalPillTitleLook.resolve(isSelected: true, controlActiveState: .active) == .label)
        #expect(TerminalPillTitleLook.resolve(isSelected: true, controlActiveState: .inactive) == .secondaryLabel)
        #expect(TerminalPillTitleLook.label.opacity == Layout.fullOpacity)
        #expect(TerminalPillTitleLook.secondaryLabel.opacity == Layout.fullOpacity)
    }

    /// For the record (the report's "before" number): the old unselected title, secondary text at the inactive tab
    /// opacity, on the panel. Fails the minimum in every scope, which is why the title no longer dims.
    @Test(arguments: ContrastScope.all)
    func theOldDimmedTitleFailedTheMinimum(scope: ContrastScope) throws {
        var old = try Surface.asset(.secondaryLabel, scope)
        old.alpha *= InactiveWindowDimming.tab(isSelected: false).opacity(in: .inactive)
        let ratio = try WCAGContrast.ratio(foreground: old, layers: [Surface.asset(.terminalBackground, scope)])
        #expect(ratio < threshold(scope), "[\(scope)]: \(ratio)")
    }
}
