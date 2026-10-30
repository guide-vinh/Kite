@testable import Kite

/// The pairs the search UI draws, read from the views. Quick Open (`QuickOpenOverlay`, `QuickOpenRowView`) is a card
/// over the faint scrim over the main area; Find in Files (`FindInFilesView`, `FindResultsList`,
/// `FindResultFileHeader`, `FindResultLineRow`, `FindOptionToggle`) sits in the sidebar. Part of
/// `UIContrastPairs.all`, so they are asserted for every theme × appearance (and High Contrast's 7:1 for text).
@MainActor
enum SearchContrastPairs {
    typealias Surface = UIContrastBackdrops

    static var all: [ContrastPair] {
        quickOpenPairs + findPairs + findTogglePairs
    }

    /// The Quick Open card as drawn: `cardBackground` over the scrim (`label` at `quickOpenScrimOpacity`) over main.
    static func quickOpenCard(_ scope: ContrastScope) throws -> [RGBA] {
        var scrim = try Surface.label(scope)
        scrim.alpha *= Layout.quickOpenScrimOpacity
        return try [Surface.main(scope), scrim, Surface.card(scope)]
    }

    static var quickOpenPairs: [ContrastPair] {
        [
            UIContrastPairs.pair("Quick Open name (label on card)", WCAGContrast.text) {
                try (Surface.label($0), quickOpenCard($0))
            },
            UIContrastPairs.pair(
                "Quick Open folder, search glyph, Indexing… / No matches (secondary on card)",
                WCAGContrast.text
            ) {
                try (Surface.secondary($0), quickOpenCard($0))
            },
            UIContrastPairs.pair("Quick Open matched characters (AccentText on card)", WCAGContrast.text) {
                try (Surface.asset(.accentText, $0), quickOpenCard($0))
            },
            UIContrastPairs.pair("Quick Open selected row (white on SelectionFill)", WCAGContrast.text) {
                try (Surface.onSelection($0), quickOpenCard($0) + [Surface.asset(.selectionFill, $0)])
            },
        ]
    }

    static var findPairs: [ContrastPair] {
        [
            UIContrastPairs.pair("Find file name, line text (label on sidebar)", WCAGContrast.text) {
                try (Surface.label($0), [Surface.sidebar($0)])
            },
            UIContrastPairs.pair(
                "Find line numbers, folder, counts, First N matches, Searching… (secondary on sidebar)",
                WCAGContrast.text
            ) {
                try (Surface.secondary($0), [Surface.sidebar($0)])
            },
            UIContrastPairs.pair("Find highlighted match (label on AccentSoft on sidebar)", WCAGContrast.text) {
                try (Surface.label($0), [Surface.sidebar($0), Surface.asset(.accentSoft, $0)])
            },
            UIContrastPairs.pair(
                "Find Showing first N results, invalid regex error (SunText on sidebar)",
                WCAGContrast.text
            ) {
                try (Surface.asset(.sunText, $0), [Surface.sidebar($0)])
            },
            UIContrastPairs.pair("Find selected line (white on SelectionFill)", WCAGContrast.text) {
                try (Surface.onSelection($0), [Surface.sidebar($0), Surface.asset(.selectionFill, $0)])
            },
        ]
    }

    /// `FindOptionToggle`'s SF Symbol: a meaningful glyph (3:1), white on `selectionFill` when on, secondary when off.
    static var findTogglePairs: [ContrastPair] {
        [
            UIContrastPairs.pair("Find option toggle on (white glyph on SelectionFill)", WCAGContrast.nonText) {
                try (Surface.onSelection($0), [Surface.sidebar($0), Surface.asset(.selectionFill, $0)])
            },
            UIContrastPairs.pair("Find option toggle off (secondary glyph on sidebar)", WCAGContrast.nonText) {
                try (Surface.secondary($0), [Surface.sidebar($0)])
            },
        ]
    }
}
