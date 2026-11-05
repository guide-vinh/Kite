import AppKit
@testable import Kite
import Testing

/// The Floating Glass colours (`docs/design/themes/shell.py` → `make themes`) in every theme, light and dark: every
/// §11 pair meets its threshold on the real assets, and the shell tokens follow their rules (spec §10). A failure is
/// fixed in the colours, never by lowering a threshold.
@MainActor
struct FloatingGlassContrastTests {
    /// Channel tolerance of the n/255 asset grid when comparing a computed flattening with a stored colour.
    private static let gridTolerance = 1.5 / 255

    @Test(arguments: ContrastScope.all)
    func everyGlassPairMeetsItsThreshold(scope: ContrastScope) throws {
        var measured = 0
        for pair in FloatingGlassContrastPairs.all {
            guard let (foreground, layers) = try pair.colors(scope) else {
                continue
            }
            measured += 1
            let ratio = WCAGContrast.ratio(foreground: foreground, layers: layers)
            let threshold = pair.threshold(in: scope)
            #expect(ratio >= threshold, "\(pair.name) [\(scope)]: \(WCAGContrast.format(ratio)) < \(threshold)")
        }
        // 5 glass surfaces (+ 2 material ones outside High Contrast) × 12 foregrounds (Label, Secondary, AccentText,
        // Accent, the code tint and the 7 bare status letters), minus AccentText on the 3 plates, plus 22 fixed pairs
        // (piece D adds Secondary on the Settings segmented track; piece E4 the focus ring on the Settings group box).
        let surfaces = scope.theme == .highContrast ? 5 : 7
        #expect(FloatingGlassContrastPairs.bareLetters.count == 7)
        #expect(measured == surfaces * 12 - 3 + 23)
    }

    /// `ShellBackground` is the flattened sidebar of `themes.py` (its fixed WINDOW colour + the material + the tint at
    /// `Palette.sidebarTintOpacity`; High Contrast: `SidebarTint`); High Contrast's glow is its shell (no glow), and
    /// its shadows are clear.
    @Test(arguments: ContrastScope.all)
    func shellTokensFollowTheirRules(scope: ContrastScope) throws {
        let shell = try UIContrastBackdrops.asset(.shellBackground, scope)
        let window = RGBA(hex: scope.isDark ? 0x1E1E1E : 0xECECEC) // themes.py WINDOW
        let flattened = try FloatingGlassContrastPairs.material(over: 0, scope).map { layers in
            WCAGContrast.flatten([window] + layers.dropFirst())
        }
        let expected = try flattened ?? UIContrastBackdrops.asset(.sidebarTint, scope)
        #expect(Self.close(shell, expected), "\(scope): \(shell) vs \(expected)")
        guard scope.theme == .highContrast else {
            return
        }
        #expect(try UIContrastBackdrops.asset(.shellGlow, scope) == shell)
        for name in [ColorAssetName.panelShadow, .chipShadow, .overlayShadow, .chipHighlight] {
            #expect(try UIContrastBackdrops.asset(name, scope).alpha == 0, "\(name.rawValue)")
        }
    }

    /// Spec §15 Q5: the M letter has its own shared token; High Contrast overrides it (stronger, 7:1).
    @Test func modifiedLetterIsSharedWithAHighContrastOverride() {
        #expect(!ColorAssetName.statusModifiedText.isThemed)
        let override = KiteTheme.namespacedAssetName(.statusModifiedText, theme: .highContrast)
        #expect(NSColor(named: override) != nil)
    }

    private static func close(_ first: RGBA, _ second: RGBA) -> Bool {
        abs(first.red - second.red) <= gridTolerance && abs(first.green - second.green) <= gridTolerance
            && abs(first.blue - second.blue) <= gridTolerance
    }
}
