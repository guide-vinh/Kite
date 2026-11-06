@testable import Kite
import SwiftUI
import Testing

/// Step 28 round B: every `Typography` font converted to a `FontToken` in round B resolves, at Medium, to the very
/// `Font` the base commit (5a87c84) used. The expected fonts are written out literally from the base sources.
extension TextSizeMediumIdentityTests {
    /// Token name, token, the base commit's `Font` (Get Info, banners, popups, empty states).
    static let roundBFonts: [(String, FontToken, Font)] = [
        ("detailTitle", Typography.detailTitle, Font.system(size: 22, weight: .semibold)),
        ("infoKey", Typography.infoKey, Font.system(size: 12)),
        ("monoPath", Typography.monoPath, Font.system(size: 11.5, design: .monospaced)),
        ("callout", Typography.callout, Font.callout),
        ("gitOperationBanner", Typography.gitOperationBanner, Font.callout.weight(.semibold)),
        ("popupField", Typography.popupField, Font.system(size: 17)),
        ("popupFieldGlyph", Typography.popupFieldGlyph, Font.system(size: 17)),
        ("popupRowTitle", Typography.popupRowTitle, Font.system(size: 13)),
        ("popupRowDetail", Typography.popupRowDetail, Font.system(size: 11.5)),
        ("popupRowIcon", Typography.popupRowIcon, Font.system(size: 14)),
        ("popupMatchLine", Typography.popupMatchLine, Font.system(size: 12, design: .monospaced)),
        ("popupMatchHit", Typography.popupMatchHit, Font.system(size: 12, weight: .semibold, design: .monospaced)),
        ("popupScopeSelected", Typography.popupScopeSelected, Font.system(size: 12, weight: .semibold)),
        ("popupScope", Typography.popupScope, Font.system(size: 12)),
        // The base wrote `Typography.callout.weight(.medium)` in `FindPreviewPane`.
        ("popupPreviewFileName", Typography.popupPreviewFileName, Font.callout.weight(.medium)),
        ("paneEmptyTitle", Typography.paneEmptyTitle, Font.system(size: 15, weight: .semibold)),
        ("compactEmptyTitle", Typography.compactEmptyTitle, Font.system(size: 14, weight: .semibold)),
        ("emptyStateMessage", Typography.emptyStateMessage, Font.system(size: 12.5)),
        ("emptyStateGlyph 24", Typography.emptyStateGlyph(pointSize: 24), Font.system(size: 24)),
        ("emptyStateGlyph 22", Typography.emptyStateGlyph(pointSize: 22), Font.system(size: 22)),
        ("primaryButton", Typography.primaryButton, Font.system(size: 12.5, weight: .semibold)),
        ("secondaryButton", Typography.secondaryButton, Font.system(size: 12.5, weight: .medium)),
        ("keyCapHint", Typography.keyCapHint, Font.system(size: 11.5)),
        ("keyCapGlyph", Typography.keyCapGlyph, Font.system(size: 10.5, weight: .medium)),
    ]

    /// Token name, token, the base commit's `Font` (project rail, Settings, Welcome).
    static let roundBChromeFonts: [(String, FontToken, Font)] = [
        ("railInitials", Typography.railInitials, Font.system(size: 13, weight: .semibold)),
        ("railPopoverName", Typography.railPopoverName, Font.headline),
        ("railPopoverLine", Typography.railPopoverLine, Font.callout),
        ("railPopoverHint", Typography.railPopoverHint, Font.caption),
        ("railPopoverGlyph", Typography.railPopoverGlyph, Font.system(size: 13)),
        ("railPopoverDot", Typography.railPopoverDot, Font.system(size: 8)),
        ("railClaudeGlyph", Typography.railClaudeGlyph, Font.system(size: 8, weight: .bold)),
        ("railFooterGlyph", Typography.railFooterGlyph, Font.system(size: 16)),
        ("railHeaderTitle", Typography.railHeaderTitle, Font.system(size: 11, weight: .semibold)),
        ("railHeaderCount", Typography.railHeaderCount, Font.system(size: 11)),
        ("railRowName", Typography.railRowName, Font.system(size: 13, weight: .medium)),
        ("railRowNameCurrent", Typography.railRowNameCurrent, Font.system(size: 13, weight: .semibold)),
        ("railRowDetail", Typography.railRowDetail, Font.system(size: 11)),
        ("railFooterLabel", Typography.railFooterLabel, Font.system(size: 13)),
        ("railFooterTrailing", Typography.railFooterTrailing, Font.system(size: 12)),
        (
            "settingsTabLabel selected",
            Typography.settingsTabLabel(selected: true),
            .system(size: 11, weight: .semibold)
        ),
        ("settingsTabLabel", Typography.settingsTabLabel(selected: false), Font.system(size: 11, weight: .regular)),
        ("settingsTabGlyph", Typography.settingsTabGlyph, Font.system(size: 18)),
        ("settingsGroupTitle", Typography.settingsGroupTitle, Font.system(size: 11, weight: .semibold)),
        ("settingsRowTitle", Typography.settingsRowTitle, Font.system(size: 13)),
        ("settingsHint", Typography.settingsHint, Font.system(size: 11)),
        ("segmentedItem selected", Typography.segmentedItem(selected: true), .system(size: 11.5, weight: .semibold)),
        ("segmentedItem", Typography.segmentedItem(selected: false), Font.system(size: 11.5, weight: .regular)),
        ("themeSwatchName selected", Typography.themeSwatchName(selected: true), .system(size: 12, weight: .semibold)),
        ("themeSwatchName", Typography.themeSwatchName(selected: false), Font.system(size: 12, weight: .regular)),
        ("welcomeTitle", Typography.welcomeTitle, Font.system(size: 30, weight: .bold)),
        ("welcomeTagline", Typography.welcomeTagline, Font.system(size: 13)),
        ("welcomeVersion", Typography.welcomeVersion, Font.system(size: 11)),
        ("welcomeButton", Typography.welcomeButton, Font.system(size: 13, weight: .semibold)),
        ("welcomeButtonGlyph", Typography.welcomeButtonGlyph, Font.system(size: 15)),
        ("welcomeRecentsHeader", Typography.welcomeRecentsHeader, Font.system(size: 11, weight: .semibold)),
        ("welcomeRecentsMenu", Typography.welcomeRecentsMenu, Font.system(size: 14)),
        ("recentName", Typography.recentName, Font.system(size: 13, weight: .semibold)),
        ("recentPath", Typography.recentPath, Font.system(size: 11)),
        ("recentBranch", Typography.recentBranch, Font.system(size: 10.5)),
        ("recentInitials", Typography.recentInitials, Font.system(size: 12, weight: .semibold)),
        ("missingBadge", Typography.missingBadge, Font.system(size: 8, weight: .bold)),
    ]

    @Test func everyRoundBFontIsTheBaseFontAtMedium() {
        for (name, token, expected) in Self.roundBFonts + Self.roundBChromeFonts {
            #expect(UIScale.medium.font(token) == expected, "\(name)")
        }
    }

    /// The banners' fonts at Medium: the error and notice bars in callout, the git operation banner in callout
    /// semibold, as the base drew them.
    @Test func bannerFontsAreTheBaseFontsAtMedium() {
        let palette = Palette(theme: .kiteSky)
        #expect(UIScale.medium.font(BannerStyle.error(palette).font) == Font.callout)
        #expect(UIScale.medium.font(BannerStyle.notice(palette).font) == Font.callout)
        let operation = BannerStyle.gitOperation(systemImage: SymbolName.error, palette: palette)
        #expect(UIScale.medium.font(operation.font) == Font.callout.weight(.semibold))
    }

    /// The empty states' title fonts and lengths at Medium (`EmptyStateStyle`, `EmptyStatePlacement`).
    @Test func emptyStateStylesAreTheBaseValuesAtMedium() {
        #expect(UIScale.medium.font(EmptyStateStyle.pane.titleFont) == Font.system(size: 15, weight: .semibold))
        #expect(UIScale.medium.font(EmptyStateStyle.compact.titleFont) == Font.system(size: 14, weight: .semibold))
        #expect(UIScale.medium.length(EmptyStateStyle.pane.plateSize) == 56)
        #expect(UIScale.medium.length(EmptyStatePlacement.sidebarTop.topPadding) == 48)
    }
}
