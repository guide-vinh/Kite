import AppKit
@testable import Kite
import Testing

/// The rail's colours (`docs/design/themes/rail.py` → `make themes`) in every theme, light and dark, on the glass
/// (piece C): text 4.5:1, badges / accent bar 3:1 on the shell and its glow, bare and under the hover and pressed /
/// current plates; white initials 4.5:1 on every avatar. High Contrast's 7:1 for
/// the rail text and the avatar initials is asserted with every other text pair in
/// `UIContrastGuardTests.highContrastTextReachesSevenToOne`. A failure is fixed in the colours, never by lowering a
/// threshold.
@MainActor
struct ProjectRailContrastTests {
    @Test(arguments: ContrastScope.all)
    func everyRailPairMeetsItsThreshold(scope: ContrastScope) throws {
        // Piece D: the Claude sparkle is white and decorative, so its pair is gone; POL2 adds Codex's grey disc (its
        // code glyph is decorative too): 6 × 5 glyph pairs.
        #expect(ProjectRailContrastPairs.all.count == (6 + 4) + 6 * 5 + 7)
        for pair in ProjectRailContrastPairs.all {
            let ratio = try pair.ratio(in: scope)
            #expect(ratio >= pair.threshold, "\(pair.name) [\(scope)]: \(ratio) < \(pair.threshold)")
        }
    }

    /// High Contrast's 7:1 list carries the rail's text pairs and every avatar's initials.
    @Test func highContrastListCoversTheRail() {
        let names = Set(UIContrastPairs.highContrastTextPairs.map(\.name))
        let rail = ProjectRailContrastPairs.textPairs + ProjectRailContrastPairs.avatarPairs
        #expect(rail.count == 6 + 4 + ProjectAvatarColor.allCases.count)
        #expect(rail.allSatisfy { names.contains($0.name) })
    }

    /// The rail sits on the glass: its former surface tokens are gone from every theme (rail.py no longer emits them).
    @Test func railSurfaceTokensAreGone() {
        for theme in ThemeID.allCases {
            for name in ["RailBackground", "RailHover", "RailActive"] {
                #expect(NSColor(named: "\(theme.assetNamespace)/\(name)") == nil, "\(theme) \(name)")
            }
        }
    }

    /// Each avatar fill is one value in light and dark; every theme but High Contrast draws the same (spec) value, and
    /// High Contrast draws a different (darker) one.
    @Test func avatarFillsAreTheSpecValuesOutsideHighContrast() throws {
        let reference = ContrastScope(theme: .kiteSky, appearance: .aqua)
        for avatar in ProjectAvatarColor.allCases {
            let spec = try UIContrastBackdrops.asset(avatar.assetName, reference)
            let highContrast = try UIContrastBackdrops.asset(avatar.assetName, reference.with(theme: .highContrast))
            #expect(highContrast != spec, "\(avatar)")
            for scope in ContrastScope.all {
                let fill = try UIContrastBackdrops.asset(avatar.assetName, scope)
                #expect(fill == (scope.theme == .highContrast ? highContrast : spec), "\(avatar) \(scope)")
            }
        }
    }
}
