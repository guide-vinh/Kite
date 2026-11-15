import AppKit
@testable import Kite

/// The git pairs (`docs/design/git/spec.md` §10), mirrored from `docs/design/themes/git.py` `git_pairs`, measured here
/// without rounding: text 4.5:1 (High Contrast 7:1 through `UIContrastPairs.highContrastTextPairs`), non-text 3:1.
@MainActor
enum GitContrastPairs {
    typealias Surface = UIContrastBackdrops

    /// One side of the diff: its band, emphasis, text and gutter tokens.
    private struct Side {
        let name: String
        let band: ColorAssetName
        let emphasis: ColorAssetName
        let text: ColorAssetName
        let gutter: ColorAssetName
    }

    private static let sides = [
        Side(
            name: "Added", band: .diffAddedBackground, emphasis: .diffAddedEmphasis, text: .diffAddedText,
            gutter: .diffGutterAdded
        ),
        Side(
            name: "Removed", band: .diffRemovedBackground, emphasis: .diffRemovedEmphasis, text: .diffRemovedText,
            gutter: .diffGutterRemoved
        ),
    ]

    /// Every editor text role on a band.
    private static let editorTexts: [ColorAssetName] = [
        .label, .secondaryLabel, .syntaxKeyword, .syntaxString, .syntaxType, .syntaxFunction, .syntaxNumber,
        .syntaxComment,
    ]

    /// A conflicted file's rows (UX2-42): name, band, gutter bar.
    private static let conflictBands: [(name: String, band: ColorAssetName, gutter: ColorAssetName)] = [
        ("conflict marker", .diffConflictMarkerBackground, .diffGutterConflictMarker),
        ("ours", .diffConflictOursBackground, .diffGutterOurs),
        ("theirs", .diffConflictTheirsBackground, .diffGutterTheirs),
    ]

    static var all: [ContrastPair] {
        sides.flatMap(sidePairs) + conflictBands.flatMap(conflictPairs) + commitPairs + sharedPairs
    }

    private static func conflictPairs(
        _ conflict: (name: String, band: ColorAssetName, gutter: ColorAssetName)
    ) -> [ContrastPair] {
        let band: [ColorAssetName] = [.contentBackground, conflict.band]
        let texts = editorTexts.map {
            pair("\($0.rawValue) on the \(conflict.name) band", WCAGContrast.text, $0, band)
        }
        let gutter = pair(
            "\(conflict.gutter.rawValue) on the editor", WCAGContrast.nonText, conflict.gutter, [.contentBackground]
        )
        return texts + [gutter]
    }

    private static func pair(
        _ name: String,
        _ threshold: Double,
        _ foreground: ColorAssetName,
        _ layers: [ColorAssetName]
    ) -> ContrastPair {
        UIContrastPairs.pair(name, threshold) { scope in
            try (Surface.asset(foreground, scope), layers.map { try Surface.asset($0, scope) })
        }
    }

    private static func sidePairs(_ side: Side) -> [ContrastPair] {
        let band: [ColorAssetName] = [.contentBackground, side.band]
        let emphasis = band + [side.emphasis]
        let texts = editorTexts.map { pair("\($0.rawValue) on the \(side.name) band", WCAGContrast.text, $0, band) }
        return texts + [
            pair("Label on the \(side.name) emphasis", WCAGContrast.text, .label, emphasis),
            pair("\(side.text.rawValue) on the editor", WCAGContrast.text, side.text, [.contentBackground]),
            pair("\(side.text.rawValue) on the \(side.name) band", WCAGContrast.text, side.text, band),
            pair("\(side.text.rawValue) on the \(side.name) emphasis", WCAGContrast.text, side.text, emphasis),
            pair("\(side.gutter.rawValue) on the editor", WCAGContrast.nonText, side.gutter, [.contentBackground]),
        ]
    }

    private static var commitPairs: [ContrastPair] {
        let hunk: [ColorAssetName] = [.contentBackground, .diffHunkBackground]
        let field: [ColorAssetName] = [.commitFieldBackground]
        return [
            pair("DiffHunkText on the hunk header", WCAGContrast.text, .diffHunkText, hunk),
            pair("Secondary on the hunk header", WCAGContrast.text, .secondaryLabel, hunk),
            pair("Label on the commit field", WCAGContrast.text, .label, field),
            pair("Secondary on the commit field", WCAGContrast.text, .secondaryLabel, field),
            pair("CommitLengthWarn on the commit field", WCAGContrast.text, .commitLengthWarn, field),
            pair("CommitLengthOver on the commit field", WCAGContrast.text, .commitLengthOver, field),
            pair("Focus ring on the commit field", WCAGContrast.nonText, .accentColor, field),
        ]
    }

    private static var sharedPairs: [ContrastPair] {
        let error: [ColorAssetName] = [.contentBackground, .errorBannerBackground]
        return [
            pair("Label on the git error strip", WCAGContrast.text, .label, error),
            pair("StatusDeletedText on the git error strip", WCAGContrast.text, .statusDeletedText, error),
            pair("Label on the git notice", WCAGContrast.text, .label, [.contentBackground, .noticeBackground]),
            pair("StatusAddedText on the card", WCAGContrast.text, .statusAddedText, [.cardBackground]),
            pair("Skeleton bar on the popup card", WCAGContrast.skeleton, .separator, [.contentBackground]),
            UIContrastPairs.pair("White on the destructive button", WCAGContrast.text) {
                try (Surface.onSelection($0), [Surface.asset(.statusConflictedBadge, $0)])
            },
        ]
    }
}
