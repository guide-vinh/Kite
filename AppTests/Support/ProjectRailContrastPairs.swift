import AppKit
@testable import Kite

/// The project rail's pairs (project rail spec §5, brief 28), on its three opaque surfaces: the rail
/// (`RailBackground`), the hover plate (`RailHover`) and the active plate (`RailActive`).
@MainActor
enum ProjectRailContrastPairs {
    typealias Surface = UIContrastBackdrops
    private static let plates: [(name: String, asset: ColorAssetName)] = [
        ("rail", .railBackground), ("hover plate", .railHover), ("active plate", .railActive),
    ]

    static var all: [ContrastPair] {
        textPairs + glyphPairs + avatarPairs
    }

    /// Secondary text on the rail and its plates (the rail's own hints and labels).
    static var textPairs: [ContrastPair] {
        plates.map { plate in
            UIContrastPairs.pair("Secondary on the \(plate.name)", WCAGContrast.text) {
                try (Surface.secondary($0), [Surface.asset(plate.asset, $0)])
            }
        }
    }

    /// Badges, the accent bar / focus ring, and the sparkle in the Claude disc (non-text, 3:1).
    static var glyphPairs: [ContrastPair] {
        let glyphs: [(name: String, asset: ColorAssetName)] = [
            ("Accent bar / focus ring", .accentColor), ("Terminal dot", .runningIndicator),
            ("Dirty dot", .railDirty), ("Claude disc", .claudeBadge),
        ]
        let onPlates = plates.flatMap { plate in
            glyphs.map { glyph in
                UIContrastPairs.pair("\(glyph.name) on the \(plate.name)", WCAGContrast.nonText) {
                    try (Surface.asset(glyph.asset, $0), [Surface.asset(plate.asset, $0)])
                }
            }
        }
        let sparkle = UIContrastPairs.pair("Sparkle (white) on the Claude disc", WCAGContrast.nonText) {
            try (Surface.onSelection($0), [Surface.asset(.claudeBadge, $0)])
        }
        return onPlates + [sparkle]
    }

    /// White initials on each avatar fill (4.5:1 in every theme; High Contrast's fills are held to 7:1 through
    /// `UIContrastPairs.highContrastTextPairs`).
    static var avatarPairs: [ContrastPair] {
        ProjectAvatarColor.allCases.map { avatar in
            UIContrastPairs.pair("White initials on the \(avatar) avatar", WCAGContrast.text) {
                try (Surface.onSelection($0), [Surface.asset(avatar.assetName, $0)])
            }
        }
    }
}
