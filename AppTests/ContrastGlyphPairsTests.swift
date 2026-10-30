import AppKit
@testable import Kite
import Testing

/// The glyph pairs of the contrast guard measure the colour the UI really draws, in every theme × appearance:
/// the tree's folder glyph is `FileIconView`'s placeholder `folder` symbol (`palette.secondaryLabel`; the loaded icon
/// is the multicolour system folder image), and the active terminal tab's indicator is `palette.accent` (the theme's
/// `AccentColor` asset). Neither is the system `controlAccentColor`, which does not follow the theme.
@MainActor
struct ContrastGlyphPairsTests {
    private func pair(named name: String) throws -> ContrastPair {
        try #require(UIContrastPairs.glyphPairs.first { $0.name == name })
    }

    @Test func scopesCoverEveryThemeInBothAppearances() {
        let scopes = ContrastScope.all.map(\.description)
        #expect(scopes.count == ThemeID.allCases.count * 2)
        #expect(Set(scopes).count == scopes.count)
    }

    @Test(arguments: ContrastScope.all)
    func folderGlyphMeasuresTheDrawnSymbolColour(scope: ContrastScope) throws {
        let measured = try pair(named: UIContrastPairs.folderGlyphName).colors(scope)
        let drawn = try UIContrastBackdrops.asset(.secondaryLabel, scope)
        print("Folder glyph [\(scope)]: measured \(measured.foreground), drawn \(drawn)")
        #expect(measured.foreground == drawn)
        #expect(try measured.layers == [UIContrastBackdrops.sidebar(scope)])
    }

    @Test(arguments: ContrastScope.all)
    func activeTabIndicatorMeasuresTheThemeAccent(scope: ContrastScope) throws {
        let measured = try pair(named: UIContrastPairs.activeTabIndicatorName).colors(scope)
        let drawn = try UIContrastBackdrops.asset(.accentColor, scope)
        print("Tab indicator [\(scope)]: measured \(measured.foreground), drawn \(drawn)")
        #expect(measured.foreground == drawn)
        #expect(try measured.layers == [UIContrastBackdrops.tabStrip(scope)])
    }
}
