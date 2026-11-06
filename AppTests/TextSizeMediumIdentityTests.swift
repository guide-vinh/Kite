import CoreGraphics
@testable import Kite
import SwiftUI
import Testing

/// Medium is today's look (step 28): every converted `FontToken` resolved at Medium is the very `Font` the base commit
/// (5a87c84) used, and every converted `ScalableLength` is the base literal. The expected values are written out
/// literally from the base sources.
struct TextSizeMediumIdentityTests {
    private static let medium = UIScale.medium

    /// Token name, token, the base commit's `Font`.
    private static let fonts: [(String, FontToken, Font)] = [
        ("headline", Typography.headline, Font.headline.weight(.semibold)),
        ("body", Typography.body, Font.body),
        ("sectionHeader", Typography.sectionHeader, Font.system(size: 11, weight: .semibold)),
        ("chip", Typography.chip, Font.callout.weight(.medium)),
        ("sectionCount", Typography.sectionCount, Font.system(size: 11)),
        ("badgeLetter", Typography.badgeLetter, Font.caption.bold()),
        ("monoSmall", Typography.monoSmall, Font.system(size: 11, design: .monospaced)),
        ("mono", Typography.mono, Font.system(size: 12, design: .monospaced)),
        ("disclosureChevron", Typography.disclosureChevron, Font.system(size: 12, weight: .semibold)),
        ("iconButtonGlyph", Typography.iconButtonGlyph, Font.system(size: 15)),
        ("statusLetter", Typography.statusLetter, Font.system(size: 11, weight: .bold)),
        ("sidebarProjectName", Typography.sidebarProjectName, Font.system(size: 13, weight: .semibold)),
        ("sidebarBranchLine", Typography.sidebarBranchLine, Font.system(size: 11, weight: .medium)),
        ("sidebarBranchGlyph", Typography.sidebarBranchGlyph, Font.system(size: 11)),
        (
            "navigatorLabel selected",
            Typography.navigatorLabel(selected: true),
            Font.system(size: 12.5, weight: .semibold)
        ),
        ("navigatorLabel", Typography.navigatorLabel(selected: false), Font.system(size: 12.5, weight: .medium)),
        ("navigatorGlyph", Typography.navigatorGlyph, Font.system(size: 13)),
        ("countBadge", Typography.countBadge, Font.system(size: 10.5, weight: .semibold)),
        ("crumb last", Typography.crumb(isLast: true), Font.system(size: 11.5, weight: .medium)),
        ("crumb", Typography.crumb(isLast: false), Font.system(size: 11.5, weight: .regular)),
        ("crumbSeparator", Typography.crumbSeparator, Font.system(size: 9, weight: .medium)),
        ("editorTabIcon", Typography.editorTabIcon, Font.system(size: 14)),
        ("editorTabClose", Typography.editorTabClose, Font.system(size: 11, weight: .semibold)),
        ("terminalNewTab", Typography.terminalNewTab, Font.system(size: 14)),
        ("terminalPillClaude", Typography.terminalPillClaude, Font.system(size: 11)),
        ("railPopoverPath", Typography.railPopoverPath, Font.system(size: 11, design: .monospaced)),
    ]

    /// Token name, token, the base commit's literal (5a87c84; `sidebarHeaderLeadingInset` was 8 + 10).
    private static let lengths: [(String, ScalableLength, CGFloat)] = [
        ("editorTabBandHeight", Layout.editorTabBandHeight, 40),
        ("editorTabChipHeight", Layout.editorTabChipHeight, 28),
        ("editorTabBandLeadingInset", Layout.editorTabBandLeadingInset, 8),
        ("editorTabChipSpacing", Layout.editorTabChipSpacing, 2),
        ("editorTabChipLeadingPadding", Layout.editorTabChipLeadingPadding, 10),
        ("editorTabChipTrailingPadding", Layout.editorTabChipTrailingPadding, 8),
        ("editorTabChipInnerGap", Layout.editorTabChipInnerGap, 7),
        ("editorTabIconSize", Layout.editorTabIconSize, 14),
        ("editorTabCloseGlyphSize", Layout.editorTabCloseGlyphSize, 11),
        ("editorTabBandTrailingInset", Layout.editorTabBandTrailingInset, 8),
        ("breadcrumbHeight", Layout.breadcrumbHeight, 24),
        ("breadcrumbHorizontalInset", Layout.breadcrumbHorizontalInset, 14),
        ("breadcrumbGap", Layout.breadcrumbGap, 5),
        ("breadcrumbSeparatorSize", Layout.breadcrumbSeparatorSize, 9),
        ("terminalHeaderHeight", Layout.terminalHeaderHeight, 36),
        ("terminalPillHeight", Layout.terminalPillHeight, 24),
        ("terminalHeaderLeadingInset", Layout.terminalHeaderLeadingInset, 8),
        ("terminalPillSpacing", Layout.terminalPillSpacing, 2),
        ("terminalPillHorizontalPadding", Layout.terminalPillHorizontalPadding, 10),
        ("terminalPillInnerGap", Layout.terminalPillInnerGap, 6),
        ("terminalPillDotSize", Layout.terminalPillDotSize, 7),
        ("terminalPillClaudeGlyphSize", Layout.terminalPillClaudeGlyphSize, 11),
        ("terminalNewTabGlyphSize", Layout.terminalNewTabGlyphSize, 14),
        ("sidebarHeaderTopPadding", Layout.sidebarHeaderTopPadding, 8),
        ("sidebarHeaderLineGap", Layout.sidebarHeaderLineGap, 2),
        ("sidebarBranchLineGap", Layout.sidebarBranchLineGap, 4),
        ("sidebarBranchGlyphSize", Layout.sidebarBranchGlyphSize, 11),
        ("sidebarHeaderBottomPadding", Layout.sidebarHeaderBottomPadding, 10),
        ("sidebarNavigatorInset", Layout.sidebarNavigatorInset, 8),
        ("sidebarHeaderLeadingInset", Layout.sidebarHeaderLeadingInset, 18),
        ("navigatorChipHeight", Layout.navigatorChipHeight, 26),
        ("navigatorChipSpacing", Layout.navigatorChipSpacing, 4),
        ("navigatorChipHorizontalPadding", Layout.navigatorChipHorizontalPadding, 10),
        ("navigatorChipInnerGap", Layout.navigatorChipInnerGap, 6),
        ("navigatorGlyphSize", Layout.navigatorGlyphSize, 13),
        ("navigatorBottomPadding", Layout.navigatorBottomPadding, 8),
        ("countBadgeHeight", Layout.countBadgeHeight, 16),
        ("countBadgeHorizontalPadding", Layout.countBadgeHorizontalPadding, 5),
        ("sidebarHeaderTrailingInset", Layout.sidebarHeaderTrailingInset, 10),
        ("iconButtonSize", Layout.iconButtonSize, 24),
        ("editorDirtyDotSize", Layout.editorDirtyDotSize, 7),
        ("editorTabMinWidth", Layout.editorTabMinWidth, 100),
        ("editorTabMaxWidth", Layout.editorTabMaxWidth, 220),
        ("editorTabTrailingControlSize", Layout.editorTabTrailingControlSize, 14),
        ("findResultRowHeight", Layout.findResultRowHeight, 22),
        ("findFileRowHeight", Layout.findFileRowHeight, 26),
        ("findLineNumberWidth", Layout.findLineNumberWidth, 34),
        ("findResultIndent", Layout.findResultIndent, 20),
        ("spacingXSmall", Layout.spacingXSmall, 4),
        ("rowInnerSpacing", Layout.rowInnerSpacing, 6),
        ("spacingMedium", Layout.spacingMedium, 8),
        ("spacingLarge", Layout.spacingLarge, 12),
        ("spacingXLarge", Layout.spacingXLarge, 16),
        ("treeRowHeight", Layout.treeRowHeight, 24),
        ("changeRowHeight", Layout.changeRowHeight, 28),
        ("branchRowHeight", Layout.branchRowHeight, 24),
        ("smallIconSize", Layout.smallIconSize, 12),
        ("mediumIconSize", Layout.mediumIconSize, 16),
        ("fileSymbolPointSize", Layout.fileSymbolPointSize, 15),
        ("statusBadgeSize", Layout.statusBadgeSize, 16),
        ("chipHorizontalPadding", Layout.chipHorizontalPadding, 7),
        ("chipVerticalPadding", Layout.chipVerticalPadding, 2),
        ("terminalTabMinWidth", Layout.terminalTabMinWidth, 120),
        ("terminalTabMaxWidth", Layout.terminalTabMaxWidth, 220),
        ("treeIndentPerLevel", Layout.treeIndentPerLevel, 14),
        ("treeDisclosureWidth", Layout.treeDisclosureWidth, 12),
    ]

    @Test func everyConvertedFontIsTheBaseFontAtMedium() {
        for (name, token, expected) in Self.fonts {
            #expect(Self.medium.font(token) == expected, "\(name)")
        }
    }

    @Test func everyConvertedLengthIsTheBaseLiteralAtMedium() {
        for (name, token, expected) in Self.lengths {
            #expect(token.base == expected, "\(name)")
            #expect(Self.medium.length(token) == expected, "\(name)")
        }
    }

    /// The tab and pill titles of the Medium sidebar set at the Medium scale: the base commit's fonts.
    @Test func tabAndPillTitlesAreTheBaseFontsAtMedium() {
        let typography = SidebarTypography.tokens(for: .medium, scale: .medium)
        #expect(typography.tabTitle(selected: true, isPreview: false) == Font.system(size: 12.5, weight: .medium))
        #expect(typography.tabTitle(selected: false, isPreview: false) == Font.system(size: 12.5, weight: .regular))
        #expect(typography.tabTitle(selected: false, isPreview: true) == Font.system(size: 12.5, weight: .regular)
            .italic())
        #expect(typography.pillTitle(selected: true) == Font.system(size: 12, weight: .medium))
        #expect(typography.pillTitle(selected: false) == Font.system(size: 12, weight: .regular))
    }
}
