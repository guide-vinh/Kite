@testable import Kite

/// The project quick switcher's colours (project switcher spec §2, tokens "Guard pairs"): every foreground of the
/// selected plate is `OnSelection`, the status glyphs and the warning sit on the card only when not selected. Part of
/// `UIContrastPairs.all`, so they are asserted for every theme × appearance.
@MainActor
enum ProjectSwitcherContrastPairs {
    typealias Surface = UIContrastBackdrops

    static var all: [ContrastPair] {
        selectedPairs + ringPairs + cardPairs
    }

    /// The selected row's 1 pt `OnSelection` avatar ring (spec §2, fix round 1) against every avatar fill; against the
    /// plate it is the glyph pair above. Non-text: a graphic edge.
    static var ringPairs: [ContrastPair] {
        ProjectAvatarColor.allCases.map { avatar in
            let name = "Project switcher selected avatar ring (white on the \(avatar) avatar)"
            return UIContrastPairs.pair(name, WCAGContrast.nonText) {
                try (Surface.onSelection($0), [Surface.asset(avatar.assetName, $0)])
            }
        }
    }

    private static var selectedPlate: @MainActor (ContrastScope) throws -> [RGBA] {
        { try SearchContrastPairs.quickOpenCard($0) + [Surface.asset(.selectionFill, $0)] }
    }

    /// Texts, "current", the ⌥⌘N text and "Folder not found" (text), the status glyphs and the badge glyph (non-text).
    static var selectedPairs: [ContrastPair] {
        let plate = selectedPlate
        return [
            UIContrastPairs.pair("Project switcher selected row text (white on SelectionFill)", WCAGContrast.text) {
                try (Surface.onSelection($0), plate($0))
            },
            UIContrastPairs
                .pair("Project switcher selected row glyphs (white on SelectionFill)", WCAGContrast.nonText) {
                    try (Surface.onSelection($0), plate($0))
                },
        ]
    }

    /// Not selected: the status glyphs and the missing folder's text on the card.
    static var cardPairs: [ContrastPair] {
        let glyphs: [(name: String, asset: ColorAssetName)] = [
            ("dirty dot", .railDirty), ("terminal", .runningIndicator), ("Claude sparkle", .claudeBadge),
        ]
        return glyphs.map { glyph in
            UIContrastPairs.pair("Project switcher \(glyph.name) on the card", WCAGContrast.nonText) {
                try (Surface.asset(glyph.asset, $0), SearchContrastPairs.quickOpenCard($0))
            }
        } + [
            UIContrastPairs.pair("Project switcher \"Folder not found\" (SunText on the card)", WCAGContrast.text) {
                try (Surface.asset(.sunText, $0), SearchContrastPairs.quickOpenCard($0))
            },
            UIContrastPairs.pair("Project switcher missing folder's name (secondary on the card)", WCAGContrast.text) {
                try (Surface.asset(.secondaryLabel, $0), SearchContrastPairs.quickOpenCard($0))
            },
        ]
    }
}
