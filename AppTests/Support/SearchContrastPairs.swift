@testable import Kite

/// The pairs the search UI draws, read from the views. Quick Open (`QuickOpenOverlay`, `QuickOpenRowView`) and Search
/// Everywhere are the level-3 card (piece E3: opaque `ContentBackground`, so the scrim under it does not matter);
/// Find in Files (`FindInFilesPopup`, `FindResultsList`,
/// `FindResultFileHeader`, `FindResultLineRow`, `FindOptionToggle`) sits on the same card since step 25 round C2. Part
/// of `UIContrastPairs.all`, so they are asserted for every theme × appearance (and High Contrast's 7:1 for text).
@MainActor
enum SearchContrastPairs {
    typealias Surface = UIContrastBackdrops

    static var all: [ContrastPair] {
        quickOpenPairs + findPairs + findTogglePairs + cardPairs
    }

    /// The popup card as drawn: opaque `ContentBackground` (spec §3) over the `Scrim` token over the main area.
    static func quickOpenCard(_ scope: ContrastScope) throws -> [RGBA] {
        try [Surface.main(scope), Surface.asset(.scrim, scope), Surface.asset(.contentBackground, scope)]
    }

    /// The card's parts added in piece E3: the selected row's icon plate, the footer and its key caps, the search hit.
    static var cardPairs: [ContrastPair] {
        [
            UIContrastPairs.pair("Popup selected row icon (white on its white@0.20 plate)", WCAGContrast.nonText) {
                var plate = try Surface.onSelection($0)
                plate.alpha *= Layout.popupSelectedPlateOpacity
                return try (Surface.onSelection($0), quickOpenCard($0) + [Surface.asset(.selectionFill, $0), plate])
            },
            UIContrastPairs.pair("Popup row icon (secondary on the CardBackground plate)", WCAGContrast.nonText) {
                try (Surface.secondary($0), quickOpenCard($0) + [Surface.card($0)])
            },
            UIContrastPairs.pair("Popup footer hint and key cap (secondary on CardBackground)", WCAGContrast.text) {
                try (Surface.secondary($0), quickOpenCard($0) + [Surface.card($0)])
            },
            UIContrastPairs.pair("Find search hit (SunText on SunFill on the card)", WCAGContrast.text) {
                try (Surface.asset(.sunText, $0), quickOpenCard($0) + [Surface.asset(.sunFill, $0)])
            },
        ]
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
            UIContrastPairs.pair("Find file name, line text (label on card)", WCAGContrast.text) {
                try (Surface.label($0), quickOpenCard($0))
            },
            UIContrastPairs.pair(
                "Find line numbers, folder, counts, First N matches, Searching… (secondary on card)",
                WCAGContrast.text
            ) {
                try (Surface.secondary($0), quickOpenCard($0))
            },
            UIContrastPairs.pair("Find highlighted match (SunText on SunFill on card)", WCAGContrast.text) {
                try (Surface.asset(.sunText, $0), quickOpenCard($0) + [Surface.asset(.sunFill, $0)])
            },
            UIContrastPairs.pair(
                "Find Showing first N results, invalid regex error (SunText on card)",
                WCAGContrast.text
            ) {
                try (Surface.asset(.sunText, $0), quickOpenCard($0))
            },
            UIContrastPairs.pair("Find selected line (white on SelectionFill)", WCAGContrast.text) {
                try (Surface.onSelection($0), quickOpenCard($0) + [Surface.asset(.selectionFill, $0)])
            },
        ]
    }

    /// `FindOptionToggle`'s SF Symbol: a meaningful glyph (3:1), `AccentText` on `AccentSoft` when on, secondary when
    /// off.
    static var findTogglePairs: [ContrastPair] {
        [
            UIContrastPairs.pair("Find option toggle on (AccentText glyph on AccentSoft)", WCAGContrast.nonText) {
                try (Surface.asset(.accentText, $0), quickOpenCard($0) + [Surface.asset(.accentSoft, $0)])
            },
            UIContrastPairs.pair("Find option toggle off (secondary glyph on card)", WCAGContrast.nonText) {
                try (Surface.secondary($0), quickOpenCard($0))
            },
            UIContrastPairs.pair("Search Everywhere selected scope (AccentText on AccentSoft)", WCAGContrast.text) {
                try (Surface.asset(.accentText, $0), quickOpenCard($0) + [Surface.asset(.accentSoft, $0)])
            },
            UIContrastPairs.pair("Search Everywhere scope (secondary on card)", WCAGContrast.text) {
                try (Surface.secondary($0), quickOpenCard($0))
            },
        ]
    }
}
