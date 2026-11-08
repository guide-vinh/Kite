import SwiftUI

/// Floating Glass type for the sidebar rows and the empty states
/// (`docs/design/floating-glass/spec.md` §6, §2; piece C).
extension Typography {
    /// A file-type SF Symbol of `pointSize` (regular weight).
    static func fileSymbol(pointSize: CGFloat) -> Font {
        Font.system(size: pointSize)
    }

    /// A status letter in a Changes row (11 bold).
    static let statusLetter = FontToken(size: statusLetterSize, weight: .bold)
    /// Point size of a status letter.
    static let statusLetterSize: CGFloat = TypeRamp.secondary

    /// The editor empty state's title (15 semibold).
    static let paneEmptyTitle = FontToken(size: paneEmptyTitleSize, weight: .semibold)
    /// Point size of the editor empty state's title.
    static let paneEmptyTitleSize: CGFloat = TypeRamp.paneTitle
    /// The terminal and sidebar empty states' title (14 semibold).
    static let compactEmptyTitle = FontToken(size: compactEmptyTitleSize, weight: .semibold)
    /// Point size of the compact empty states' title.
    static let compactEmptyTitleSize: CGFloat = TypeRamp.compactTitle
    /// An empty state's sentence (12.5).
    static let emptyStateMessage = FontToken(size: emptyStateMessageSize)
    /// Point size of an empty state's sentence.
    static let emptyStateMessageSize: CGFloat = TypeRamp.tab
    /// An empty state's glyph of `pointSize` (24 editor, 22 terminal and sidebar).
    static func emptyStateGlyph(pointSize: ScalableLength) -> FontToken {
        FontToken.glyph(pointSize)
    }

    /// The empty state's primary button title (12.5 semibold).
    static let primaryButton = FontToken(size: emptyStateMessageSize, weight: .semibold)
    /// The empty state's secondary button title (12.5 medium).
    static let secondaryButton = FontToken(size: emptyStateMessageSize, weight: .medium)
    /// A key cap hint's label (11.5) and the shortcut on a primary button.
    static let keyCapHint = FontToken(size: keyCapHintSize)
    /// Point size of a key cap hint's label.
    static let keyCapHintSize: CGFloat = TypeRamp.hint
    /// A key cap's text (10.5 medium, spec §9): at every UI text size one point below the resolved hint (ADR 0036).
    static let keyCapGlyph = FontToken(size: keyCapGlyphSize, weight: .medium, tierOffset: keyCapHintOffset)
    /// Point size of a key cap's text.
    static let keyCapGlyphSize: CGFloat = TypeRamp.caption
    /// How far a key cap's text sits below the hint size beside it.
    static let keyCapHintOffset: CGFloat = 1
}
