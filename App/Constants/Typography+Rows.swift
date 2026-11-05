import SwiftUI

/// Floating Glass type for the sidebar rows and the empty states
/// (`docs/design/floating-glass/spec.md` §6, §2; piece C).
extension Typography {
    /// A file-type SF Symbol of `pointSize` (regular weight).
    static func fileSymbol(pointSize: CGFloat) -> Font {
        Font.system(size: pointSize)
    }

    /// A status letter in a Changes row (11 bold).
    static let statusLetter = Font.system(size: statusLetterSize, weight: .bold)
    /// Point size of a status letter.
    static let statusLetterSize: CGFloat = TypeRamp.secondary

    /// The editor empty state's title (15 semibold).
    static let paneEmptyTitle = Font.system(size: paneEmptyTitleSize, weight: .semibold)
    /// Point size of the editor empty state's title.
    static let paneEmptyTitleSize: CGFloat = TypeRamp.paneTitle
    /// The terminal and sidebar empty states' title (14 semibold).
    static let compactEmptyTitle = Font.system(size: compactEmptyTitleSize, weight: .semibold)
    /// Point size of the compact empty states' title.
    static let compactEmptyTitleSize: CGFloat = TypeRamp.compactTitle
    /// An empty state's sentence (12.5).
    static let emptyStateMessage = Font.system(size: emptyStateMessageSize)
    /// Point size of an empty state's sentence.
    static let emptyStateMessageSize: CGFloat = TypeRamp.tab
    /// An empty state's glyph of `pointSize` (24 editor, 22 terminal and sidebar).
    static func emptyStateGlyph(pointSize: CGFloat) -> Font {
        Font.system(size: pointSize)
    }

    /// The empty state's primary button title (12.5 semibold).
    static let primaryButton = Font.system(size: emptyStateMessageSize, weight: .semibold)
    /// The empty state's secondary button title (12.5 medium).
    static let secondaryButton = Font.system(size: emptyStateMessageSize, weight: .medium)
    /// A key cap hint's label (11.5) and the shortcut on a primary button.
    static let keyCapHint = Font.system(size: keyCapHintSize)
    /// Point size of a key cap hint's label.
    static let keyCapHintSize: CGFloat = TypeRamp.hint
    /// A key cap's text (10.5 medium, spec §9).
    static let keyCapGlyph = Font.system(size: keyCapGlyphSize, weight: .medium)
    /// Point size of a key cap's text.
    static let keyCapGlyphSize: CGFloat = TypeRamp.caption
}
