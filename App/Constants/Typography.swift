import SwiftUI

/// The app's type scale (SF Pro system text styles; SF Mono for paths and hashes), named by role.
enum Typography {
    /// "Welcome to Kite" (26 bold; tracked by `welcomeTitleTracking`).
    static let welcomeTitle = Font.system(size: welcomeTitleSize, weight: .bold)
    /// Point size of the Welcome title.
    static let welcomeTitleSize: CGFloat = 26
    /// Letter spacing of the Welcome title.
    static let welcomeTitleTracking: CGFloat = -0.4
    /// The Welcome subtitle (title3, regular).
    static let welcomeSubtitle = Font.title3
    /// File or project name in the main area (22 semibold; tracked by `detailTitleTracking`).
    static let detailTitle = Font.system(size: detailTitleSize, weight: .semibold)
    /// Point size of the Get Info name.
    static let detailTitleSize: CGFloat = 22
    /// Letter spacing of the Get Info name.
    static let detailTitleTracking: CGFloat = -0.3
    /// Get Info card keys (12, shown in secondary).
    static let infoKey = Font.system(size: infoKeySize)
    /// Point size of a Get Info card key.
    static let infoKeySize: CGFloat = 12
    /// Get Info path (SF Mono 11.5).
    static let monoPath = Font.system(size: Layout.monoPathFontSize, design: .monospaced)
    /// Pane-level empty-state title, e.g. the terminal (title2, bold).
    static let paneEmptyStateTitle = Font.title2.bold()
    /// Compact (sidebar) empty-state title (title3, semibold).
    static let compactEmptyStateTitle = Font.title3.weight(.semibold)
    /// Branch name, recent project name (headline, semibold).
    static let headline = Font.headline.weight(.semibold)
    /// Tree rows, change rows, detail values.
    static let body = Font.body
    /// Tab titles, bars, banners, empty-state descriptions, detail keys.
    static let callout = Font.callout
    /// Section headers (11 semibold, uppercase and tracked by `SectionHeaderView`; shown in secondary).
    static let sectionHeader = Font.system(size: sectionHeaderSize, weight: .semibold)
    /// Point size of a section header.
    static let sectionHeaderSize: CGFloat = 11
    /// The merge / rebase (git operation) banner message (callout, semibold).
    static let gitOperationBanner = Font.callout.weight(.semibold)
    /// The trailing chevron on the highlighted recent project row.
    static let recentChevron = Font.system(size: Layout.recentChevronSize, weight: .semibold)
    /// The ↑↓ chip (callout, medium, monospaced digits).
    static let chip = Font.callout.weight(.medium)
    /// The terminal strip's branch accessory (callout, medium, in AccentText).
    static let branchAccessory = Font.callout.weight(.medium)
    /// The count after a section header's title (11 regular, secondary).
    static let sectionCount = Font.system(size: sectionHeaderSize)
    /// Status badge letters (caption, bold).
    static let badgeLetter = Font.caption.bold()
    /// Paths and commit hashes (SF Mono, small).
    static let monoSmall = Font.system(size: Layout.monoSmallFontSize, design: .monospaced)
    /// Larger monospaced text (SF Mono, regular).
    static let mono = Font.system(size: Layout.monoFontSize, design: .monospaced)
    /// The close glyph of a terminal tab.
    static let terminalTabClose = Font.system(size: Layout.terminalTabCloseGlyphSize, weight: .semibold)
    /// The preview editor tab's title: italic, as in VS Code (replaced by the next file opened from a selection).
    static let editorPreviewTabTitle = Font.callout.italic()
    /// The 12 pt tree disclosure chevron.
    static let disclosureChevron = Font.system(size: Layout.smallIconSize, weight: .semibold)
    /// The warning glyph of the badge on a missing recent project's folder icon.
    static let missingBadge = Font.system(size: Layout.missingBadgeGlyphSize, weight: .bold)
    /// The 28 pt empty-state glyph.
    static let emptyStateIcon = Font.system(size: Layout.emptyStateIconSize)
    /// The check mark on the selected theme card in Settings.
    static let themeCheckmark = Font.system(size: Layout.themeCheckmarkSize)
    /// An SF Symbol standing in for a real file icon of `size` points (a symbol's glyph fills less of its box).
    static func iconSymbol(fitting size: CGFloat) -> Font {
        Font.system(size: size * Layout.symbolToIconScale)
    }
}
