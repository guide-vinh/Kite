import SwiftUI

/// Floating Glass type for the sidebar rows, the empty states and the Settings tab bar
/// (`docs/design/floating-glass/spec.md` §6, §2; piece C).
extension Typography {
    /// The sidebar header's view-options glyph (15).
    static let viewOptionsGlyph = Font.system(size: viewOptionsGlyphSize)
    /// Point size of the view-options glyph.
    static let viewOptionsGlyphSize: CGFloat = 15
    /// A file-type SF Symbol of `pointSize` (regular weight).
    static func fileSymbol(pointSize: CGFloat) -> Font {
        Font.system(size: pointSize)
    }

    /// A status letter in a Changes row (11 bold).
    static let statusLetter = Font.system(size: statusLetterSize, weight: .bold)
    /// Point size of a status letter.
    static let statusLetterSize: CGFloat = 11

    /// The editor empty state's title (15 semibold).
    static let paneEmptyTitle = Font.system(size: paneEmptyTitleSize, weight: .semibold)
    /// Point size of the editor empty state's title.
    static let paneEmptyTitleSize: CGFloat = 15
    /// The terminal and sidebar empty states' title (14 semibold).
    static let compactEmptyTitle = Font.system(size: compactEmptyTitleSize, weight: .semibold)
    /// Point size of the compact empty states' title.
    static let compactEmptyTitleSize: CGFloat = 14
    /// An empty state's sentence (12.5).
    static let emptyStateMessage = Font.system(size: emptyStateMessageSize)
    /// Point size of an empty state's sentence.
    static let emptyStateMessageSize: CGFloat = 12.5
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
    static let keyCapHintSize: CGFloat = 11.5
    /// A key cap's text (10.5 medium, spec §9).
    static let keyCapGlyph = Font.system(size: keyCapGlyphSize, weight: .medium)
    /// Point size of a key cap's text.
    static let keyCapGlyphSize: CGFloat = 10.5

    /// A Settings tab's label: 11, semibold when selected (spec §6).
    static func settingsTabLabel(selected: Bool) -> Font {
        Font.system(size: settingsTabLabelSize, weight: selected ? .semibold : .regular)
    }

    /// Point size of a Settings tab's label.
    static let settingsTabLabelSize: CGFloat = 11
    /// A Settings tab's glyph (18).
    static let settingsTabGlyph = Font.system(size: settingsTabGlyphSize)
    /// Point size of a Settings tab's glyph.
    static let settingsTabGlyphSize: CGFloat = 18
}
