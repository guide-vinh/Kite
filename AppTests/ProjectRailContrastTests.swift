import AppKit
@testable import Kite
import Testing

/// The rail's colours (`docs/design/themes/rail.py` → `make themes`) in every theme, light and dark: text 4.5:1,
/// badges / accent bar 3:1 on the rail and both plates, white initials 4.5:1 on every avatar. High Contrast's 7:1 for
/// the rail text and the avatar initials is asserted with every other text pair in
/// `UIContrastGuardTests.highContrastTextReachesSevenToOne`. A failure is fixed in the colours, never by lowering a
/// threshold.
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

    /// High Contrast's 7:1 list carries the rail's text pairs and every avatar's initials.
    @Test func highContrastListCoversTheRail() {
        let names = Set(UIContrastPairs.highContrastTextPairs.map(\.name))
        let rail = ProjectRailContrastPairs.textPairs + ProjectRailContrastPairs.avatarPairs
        #expect(rail.count == 3 + ProjectAvatarColor.allCases.count)
        #expect(rail.allSatisfy { names.contains($0.name) })
    }

    /// The hover plate reads as a plate: darker than the rail in light mode, lighter in dark.
    @Test(arguments: ContrastScope.all)
    func hoverPlateIsOnTheRightSideOfTheRail(scope: ContrastScope) throws {
        let rail = try WCAGContrast.relativeLuminance(UIContrastBackdrops.asset(.railBackground, scope))
        let hover = try WCAGContrast.relativeLuminance(UIContrastBackdrops.asset(.railHover, scope))
        #expect(scope.isDark ? hover > rail : hover < rail, "\(scope)")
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
