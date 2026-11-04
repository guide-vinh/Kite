import AppKit
@testable import Kite
import Testing

/// The rail's colours (`docs/design/themes/rail.py` → `make themes`) in every theme, light and dark: text 4.5:1,
/// badges / accent bar 3:1 on the rail and both plates, white initials 4.5:1 on every avatar. A failure is fixed in
/// the colours, never by lowering a threshold.
@MainActor
struct ProjectRailContrastTests {
    @Test(arguments: ContrastScope.all)
    func everyRailPairMeetsItsThreshold(scope: ContrastScope) throws {
        #expect(ProjectRailContrastPairs.all.count == 3 + 3 * 4 + 1 + 7)
        for pair in ProjectRailContrastPairs.all {
            let ratio = try pair.ratio(in: scope)
            #expect(ratio >= pair.threshold, "\(pair.name) [\(scope)]: \(ratio) < \(pair.threshold)")
        }
    }

    /// High Contrast's text target (7:1) for the rail's text on its surfaces. The avatar initials are not held to it:
    /// the fills are one fixed set in every theme (spec §1: a project keeps its colour), measured at 4.5 above.
    @Test(arguments: [NSAppearance.Name.aqua, .darkAqua])
    func highContrastRailTextReachesSevenToOne(appearance: NSAppearance.Name) throws {
        let scope = ContrastScope(theme: .highContrast, appearance: appearance)
        for pair in ProjectRailContrastPairs.textPairs {
            let ratio = try pair.ratio(in: scope)
            #expect(ratio >= WCAGContrast.highContrastText, "\(pair.name) [\(scope)]: \(ratio)")
        }
    }

    /// The hover plate reads as a plate: darker than the rail in light mode, lighter in dark.
    @Test(arguments: ContrastScope.all)
    func hoverPlateIsOnTheRightSideOfTheRail(scope: ContrastScope) throws {
        let rail = try WCAGContrast.relativeLuminance(UIContrastBackdrops.asset(.railBackground, scope))
        let hover = try WCAGContrast.relativeLuminance(UIContrastBackdrops.asset(.railHover, scope))
        #expect(scope.isDark ? hover > rail : hover < rail, "\(scope)")
    }

    /// The avatar fills are one set: the same value in light and dark and in every theme.
    @Test func avatarFillsAreThemeIndependent() throws {
        for avatar in ProjectAvatarColor.allCases {
            #expect(!avatar.assetName.isThemed)
            let reference = try UIContrastBackdrops.asset(avatar.assetName, ContrastScope.all[0])
            for scope in ContrastScope.all {
                #expect(try UIContrastBackdrops.asset(avatar.assetName, scope) == reference, "\(avatar) \(scope)")
            }
        }
    }
}
