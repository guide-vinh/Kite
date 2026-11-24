import AppKit
@testable import Kite

/// The project rail's pairs (project rail spec §5, brief 28; on the glass since Floating Glass piece C), mirrored from
/// `docs/design/themes/rail.py` `rail_pairs`: the rail has no fill of its own, so its surfaces are the shell and its
/// glow, each bare, with the hover plate (`HoverFill`) and with the pressed / current plate (`PressedFill`).
@MainActor
enum ProjectRailContrastPairs {
    typealias Surface = UIContrastBackdrops

    /// A rail surface: its name, its layers (bottom first) and whether it is the pressed / current plate.
    struct RailSurface {
        let name: String
        let layers: [ColorAssetName]
        var isPressed: Bool {
            layers.contains(.pressedFill)
        }
    }

    static var surfaces: [RailSurface] {
        [ColorAssetName.shellBackground, .shellGlow].flatMap { base in
            [
                RailSurface(name: base.rawValue, layers: [base]),
                RailSurface(name: "\(base.rawValue)+hover", layers: [base, .hoverFill]),
                RailSurface(name: "\(base.rawValue)+pressed", layers: [base, .pressedFill]),
            ]
        }
    }

    static var all: [ContrastPair] {
        textPairs + glyphPairs + avatarPairs
    }

    private static func layers(_ surface: RailSurface, _ scope: ContrastScope) throws -> [RGBA] {
        try surface.layers.map { try Surface.asset($0, scope) }
    }

    /// Label on every rail surface (the expanded rows' names, and their second line on the pressed / current plate);
    /// Secondary on the rest and hover surfaces (the second line elsewhere, the header, the footer rows).
    static var textPairs: [ContrastPair] {
        surfaces.flatMap { surface in
            let label = UIContrastPairs.pair("Label on the rail \(surface.name)", WCAGContrast.text) {
                try (Surface.label($0), layers(surface, $0))
            }
            guard !surface.isPressed else {
                return [label]
            }
            let secondary = UIContrastPairs.pair("Secondary on the rail \(surface.name)", WCAGContrast.text) {
                try (Surface.secondary($0), layers(surface, $0))
            }
            return [label, secondary]
        }
    }

    /// Badges and the accent bar / focus ring (non-text, 3:1). The sparkle in the Claude disc is white and decorative.
    static var glyphPairs: [ContrastPair] {
        let glyphs: [(name: String, asset: ColorAssetName)] = [
            ("Accent bar / focus ring", .accentColor), ("Terminal dot", .runningIndicator),
            ("Dirty dot", .railDirty), ("Claude disc", .claudeBadge),
        ]
        return surfaces.flatMap { surface in
            glyphs.map { glyph in
                UIContrastPairs.pair("\(glyph.name) on the rail \(surface.name)", WCAGContrast.nonText) {
                    try (Surface.asset(glyph.asset, $0), layers(surface, $0))
                }
            } + [
                // POL2: Codex's disc is `SecondaryLabel`; its code glyph, in the shell colour, is decorative.
                UIContrastPairs.pair("Codex disc on the rail \(surface.name)", WCAGContrast.nonText) {
                    try (Surface.secondary($0), layers(surface, $0))
                },
            ]
        }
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
