import AppKit
@testable import Kite
import Testing

/// The reduced render matrix keeps the all-normal and the all-worst combination of the axes a test varies, and every
/// combination when full (brief RV1-P3 A).
struct RenderMatrixTests {
    private let reduced = RenderMatrix(isFull: false)
    private let full = RenderMatrix(isFull: true)
    private let sizes: [UITextSize] = [.medium, .extraLarge]
    private let languages = ["en", "vi"]
    private let themes: [ThemeID] = [.kiteSky, .highContrast]
    /// A render's environment (`KITE_SNAPSHOT_DIR` set); without it the fixtures run in audit mode.
    private static let rendering = ["KITE_SNAPSHOT_DIR": "renders"]

    private static func rendering(_ extra: [String: String]) -> [String: String] {
        rendering.merging(extra) { _, new in new }
    }

    @Test func oneAxisKeepsNormalAndWorst() {
        #expect(reduced.appearances().map(\.name) == ["light", "dark"])
        #expect(reduced.sizes(UITextSize.allCases) == [.medium, .extraLarge])
        #expect(reduced.languages(languages) == languages)
        #expect(reduced.themes(ThemeID.allCases) == [.kiteSky])
    }

    @Test func twoAxesKeepTheTwoEnds() {
        let names = reduced.sizes(sizes).flatMap { size in
            reduced.with(size: size, in: sizes).appearances().map { "\(size.rawValue)-\($0.name)" }
        }
        #expect(names == ["medium-light", "extraLarge-dark"])
    }

    @Test func threeAxesKeepTheTwoEnds() {
        #expect(cells(of: reduced, themes: [.paper]) == ["medium-en-light", "extraLarge-vi-dark"])
    }

    @Test func fourAxesWithKiteSkyKeepItAtBothEnds() {
        #expect(cells(of: reduced, themes: ThemeID.allCases) == [
            "kiteSky-medium-en-light", "kiteSky-extraLarge-vi-dark",
        ])
    }

    @Test func singleValueAxisMatchesBothEnds() {
        let dark: [RenderMatrix.Appearance] = [("dark", .darkAqua)]
        #expect(reduced.appearances(dark).map(\.name) == ["dark"])
        let small = reduced.with(size: .small, in: [.small])
        #expect(small.appearances().map(\.name) == ["light", "dark"])
        #expect(reduced.with(theme: .paper, in: [.paper]).languages(languages) == languages)
    }

    @Test func listsWithoutMediumOrKiteSkyUseFirstAndLargest() {
        #expect(reduced.sizes([.small, .large, .extraLarge]) == [.small, .extraLarge])
        #expect(reduced.sizes([.large, .small]) == [.large])
        #expect(RenderMatrix.levels(ofSize: .small, in: [.large, .small]) == [])
        #expect(RenderMatrix.levels(ofSize: .large, in: [.large, .small]) == .both)
        #expect(reduced.themes([.paper, .fern]) == [.paper])
        #expect(reduced.languages(["vi", "en"]) == ["vi", "en"])
        #expect(reduced.languages(["fr", "de"]) == ["fr", "de"])
        #expect(reduced.with(language: "fr", in: ["fr", "de"]).levels == .normal)
    }

    @Test func argumentAxesArePaired() {
        let pairs = reduced.pairs([.small, .extraLarge], languages).map { "\($0.0.rawValue)-\($0.1)" }
        #expect(pairs == ["small-en", "extraLarge-vi"])
        let fullPairs = full.pairs([.small, .extraLarge], languages).map { "\($0.0.rawValue)-\($0.1)" }
        #expect(fullPairs == ["small-en", "small-vi", "extraLarge-en", "extraLarge-vi"])
        let byArguments = reduced.with(size: .extraLarge, in: sizes).with(language: "vi", in: languages)
        #expect(byArguments.appearances().map(\.name) == ["dark"])
        #expect(reduced.with(size: .medium, in: sizes).with(language: "vi", in: languages).appearances().isEmpty)
    }

    @Test func fullKeepsEveryCombination() {
        #expect(cells(of: full, themes: themes).count == 2 * 2 * 2 * 2)
        #expect(full.with(size: .large, in: UITextSize.allCases).themes(ThemeID.allCases) == ThemeID.allCases)
    }

    @Test func fullFlagComesFromTheEnvironment() {
        let suite = "GitDiffSnapshotTests"
        #expect(RenderMatrix(suiteName: suite, environment: Self.rendering).isFull == false)
        #expect(RenderMatrix(suiteName: suite, environment: Self.rendering(["KITE_RENDER_FULL": "1"])).isFull)
        #expect(!RenderMatrix(suiteName: suite, environment: Self.rendering(["KITE_RENDER_FULL": "0"])).isFull)
        #expect(!RenderMatrix(suiteName: suite, environment: Self.rendering(["KITE_RENDER_FULL": ""])).isFull)
        #expect(RenderMatrix(suiteName: suite, environment: Self.rendering).levels == .both)
    }

    @Test func alwaysFullSuitesIgnoreTheFlag() {
        for suite in ["TextSizeSnapshotTests", "ThemesOverviewSnapshotTests", "SettingsSnapshotTests"] {
            #expect(RenderMatrix.alwaysFullSuites.contains(suite))
            #expect(RenderMatrix(suiteName: suite, environment: Self.rendering).isFull)
        }
        #expect(RenderMatrix(suite: SettingsSnapshotTests.self, environment: Self.rendering).isFull)
        #expect(!RenderMatrix(suite: GitDiffSnapshotTests.self, environment: Self.rendering).isFull)
    }

    /// Audit mode (`make test`, no `KITE_SNAPSHOT_DIR`): the worst combination only, for every suite, whatever the
    /// full flag says (brief RV1-P4 C).
    @Test func auditModeKeepsOnlyTheWorstCombination() {
        let environments: [[String: String]] = [[:], ["KITE_RENDER_FULL": "1"]]
        for environment in environments {
            for suite in ["GitDiffSnapshotTests", "TextSizeSnapshotTests", "SettingsSnapshotTests"] {
                let audit = RenderMatrix(suiteName: suite, environment: environment)
                #expect(!audit.isFull)
                #expect(audit.levels == .worst)
                #expect(cells(of: audit, themes: ThemeID.allCases) == ["kiteSky-extraLarge-vi-dark"])
                #expect(audit.pairs([.small, .extraLarge], languages).map { "\($0.0.rawValue)-\($0.1)" } == [
                    "extraLarge-vi",
                ])
            }
        }
        #expect(RenderMatrix.isRendering(in: Self.rendering))
        #expect(!RenderMatrix.isRendering(in: [:]))
    }

    /// `[theme-]size-language-appearance` of every cell `matrix` keeps when a test loops themes (if more than one),
    /// the two sizes, the two locales and both appearances, narrowing at each level.
    private func cells(of matrix: RenderMatrix, themes: [ThemeID]) -> [String] {
        let showsTheme = themes.count > 2
        return matrix.themes(themes).flatMap { theme in
            let byTheme = matrix.with(theme: theme, in: themes)
            return byTheme.sizes(sizes).flatMap { size in
                let bySize = byTheme.with(size: size, in: sizes)
                return bySize.languages(languages).flatMap { language in
                    bySize.with(language: language, in: languages).appearances().map {
                        (showsTheme ? "\(theme.rawValue)-" : "") + "\(size.rawValue)-\(language)-\($0.name)"
                    }
                }
            }
        }
    }
}
