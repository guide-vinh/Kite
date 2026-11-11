import SwiftUI

/// Type of the Markdown preview: GitHub-like heading sizes over a 14 pt body; every token follows the UI text size.
extension Typography {
    /// Paragraphs, list items, quotes and table cells.
    static let markdownBody = FontToken(size: TypeRamp.compactTitle)
    /// Table header cells.
    static let markdownTableHeader = FontToken(size: TypeRamp.compactTitle, weight: .semibold)
    /// Headings, level 1 to 6.
    static let markdownHeadings: [FontToken] = [
        FontToken(size: 26, weight: .bold),
        FontToken(size: 21, weight: .semibold),
        FontToken(size: TypeRamp.field, weight: .semibold),
        FontToken(size: TypeRamp.paneTitle, weight: .semibold),
        FontToken(size: TypeRamp.compactTitle, weight: .semibold),
        FontToken(size: TypeRamp.body, weight: .semibold),
    ]
    /// Headings up to this level have a rule under them, as GitHub draws them.
    static let markdownRuledHeadingLevel = 2
    /// The image preview's size info and zoom percentage.
    static let imagePreviewInfo = FontToken.style(.callout)

    /// The heading token of `level` (clamped to 1…6).
    static func markdownHeading(level: Int) -> FontToken {
        markdownHeadings[min(max(level, 1), markdownHeadings.count) - 1]
    }
}
