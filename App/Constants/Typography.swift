import SwiftUI

/// The app's type scale (SF Pro system text styles; SF Mono for paths and hashes), named by role.
enum Typography {
    /// File or project name in the main area (22 semibold; tracked by `detailTitleTracking`).
    static let detailTitle = Font.system(size: detailTitleSize, weight: .semibold)
    /// Point size of the Get Info name.
    static let detailTitleSize: CGFloat = 22
    /// Letter spacing of the Get Info name.
    static let detailTitleTracking: CGFloat = -0.3
    /// Get Info card keys (12, shown in secondary).
    static let infoKey = Font.system(size: infoKeySize)
    /// Point size of a Get Info card key.
    static let infoKeySize: CGFloat = TypeRamp.small
    /// Get Info path (SF Mono 11.5).
    static let monoPath = Font.system(size: Layout.monoPathFontSize, design: .monospaced)
    /// Branch name, recent project name (headline, semibold).
    static let headline = Font.headline.weight(.semibold)
    /// Tree rows, change rows, detail values.
    static let body = Font.body
    /// Tab titles, bars, banners, empty-state descriptions, detail keys.
    static let callout = Font.callout
    /// Section headers (11 semibold, uppercase and tracked by `SectionHeaderView`; shown in secondary).
    static let sectionHeader = Font.system(size: sectionHeaderSize, weight: .semibold)
    /// Point size of a section header.
    static let sectionHeaderSize: CGFloat = TypeRamp.secondary
    /// The merge / rebase (git operation) banner message (callout, semibold).
    static let gitOperationBanner = Font.callout.weight(.semibold)
    /// The ↑↓ chip (callout, medium, monospaced digits).
    static let chip = Font.callout.weight(.medium)
    /// The count after a section header's title (11 regular, secondary).
    static let sectionCount = Font.system(size: sectionHeaderSize)
    /// Status badge letters (caption, bold).
    static let badgeLetter = Font.caption.bold()
    /// Paths and commit hashes (SF Mono, small).
    static let monoSmall = Font.system(size: Layout.monoSmallFontSize, design: .monospaced)
    /// Larger monospaced text (SF Mono, regular).
    static let mono = Font.system(size: Layout.monoFontSize, design: .monospaced)
    /// The 12 pt tree disclosure chevron.
    static let disclosureChevron = Font.system(size: Layout.smallIconSize, weight: .semibold)
    /// An SF Symbol standing in for a real file icon of `size` points (a symbol's glyph fills less of its box).
    static func iconSymbol(fitting size: CGFloat) -> Font {
        Font.system(size: size * Layout.symbolToIconScale)
    }
}
