import AppKit
@testable import Kite
import Testing

/// The 19 git colours (`docs/design/themes/git.py` → `make themes`) in every theme, light and dark, at the thresholds
/// of spec §10, unrounded. A failure is fixed in the colours, never by lowering a threshold. High Contrast's 7:1 is
/// asserted with every other text pair in `UIContrastGuardTests.highContrastTextReachesSevenToOne`.
@MainActor
struct GitContrastTests {
    private static let gitTokens: [ColorAssetName] = [
        .diffAddedBackground, .diffAddedEmphasis, .diffRemovedBackground, .diffRemovedEmphasis, .diffAddedText,
        .diffRemovedText, .diffGutterAdded, .diffGutterRemoved, .diffHunkBackground, .diffHunkText,
        .commitFieldBackground, .commitLengthWarn, .commitLengthOver,
        .diffConflictMarkerBackground, .diffConflictOursBackground, .diffConflictTheirsBackground,
        .diffGutterConflictMarker, .diffGutterOurs, .diffGutterTheirs,
    ]

    @Test(arguments: ContrastScope.all)
    func everyGitPairMeetsItsThreshold(scope: ContrastScope) throws {
        // Per side 8 editor texts + emphasis + 3 Diff*Text + gutter; per conflict band (UX2-42) 8 editor texts +
        // gutter; 7 commit / hunk pairs; 5 shared; the skeleton.
        #expect(GitContrastPairs.all.count == 2 * 13 + 3 * 9 + 7 + 5 + 1)
        for pair in GitContrastPairs.all {
            let ratio = try pair.ratio(in: scope)
            #expect(ratio >= pair.threshold, "\(pair.name) [\(scope)]: \(ratio) < \(pair.threshold)")
        }
    }

    @Test func everyThemeHasTheNineteenTokens() {
        #expect(Self.gitTokens.count == 19)
        for theme in ThemeID.allCases {
            for token in Self.gitTokens {
                #expect(NSColor(named: "\(theme.assetNamespace)/\(token.rawValue)") != nil, "\(theme) \(token)")
            }
        }
    }

    @Test func theHighContrastListCoversTheGitTextPairs() {
        let names = Set(UIContrastPairs.highContrastTextPairs.map(\.name))
        let text = GitContrastPairs.all.filter { $0.threshold == WCAGContrast.text }
        #expect(text.count == 2 * 12 + 3 * 8 + 6 + 5)
        #expect(text.allSatisfy { names.contains($0.name) })
    }
}
