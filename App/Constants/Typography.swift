import SwiftUI

/// The app's type scale (SF Pro system text styles; SF Mono for paths and hashes), named by role.
enum Typography {
    /// "Welcome to Kite" (largeTitle, bold).
    static let welcomeTitle = Font.largeTitle.bold()
    /// The Welcome subtitle (title3, regular).
    static let welcomeSubtitle = Font.title3
    /// File or project name in the main area (title, semibold).
    static let detailTitle = Font.title.weight(.semibold)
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
    /// Sidebar section headers (subheadline, bold; shown in secondary for contrast).
    static let sectionHeader = Font.subheadline.bold()
    /// The terminal strip's branch accessory (caption, regular).
    static let branchAccessory = Font.caption
    /// The count in a Changes section header's capsule (caption, medium).
    static let countCapsule = Font.caption.weight(.medium)
    /// Status badge letters (caption, bold).
    static let badgeLetter = Font.caption.bold()
    /// Paths and commit hashes (SF Mono, small).
    static let monoSmall = Font.system(size: Layout.monoSmallFontSize, design: .monospaced)
    /// Larger monospaced text (SF Mono, regular).
    static let mono = Font.system(size: Layout.monoFontSize, design: .monospaced)
    /// The close glyph of a terminal tab.
    static let terminalTabClose = Font.system(size: Layout.terminalTabCloseGlyphSize, weight: .semibold)
    /// The 12 pt tree disclosure chevron.
    static let disclosureChevron = Font.system(size: Layout.smallIconSize, weight: .semibold)
    /// The folder glyph of a 44 pt recent project row (title2, so it spans the row's two lines).
    static let recentProjectIcon = Font.title2
    /// The 28 pt empty-state glyph.
    static let emptyStateIcon = Font.system(size: Layout.emptyStateIconSize)
    /// An SF Symbol standing in for a real file icon of `size` points (a symbol's glyph fills less of its box).
    static func iconSymbol(fitting size: CGFloat) -> Font {
        Font.system(size: size * Layout.symbolToIconScale)
    }
}
