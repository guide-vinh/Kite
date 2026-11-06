import AppKit
@testable import Kite
import SwiftUI
import Testing

/// The sidebar text size (step 22) composes with the UI text size (step 28, Q2): the sidebar set's tokens are scaled
/// by the UI scale. Medium × Medium is the original set; Large × Extra Large scales the Large set.
struct SidebarTypographyScaleTests {
    @Test func mediumTimesMediumIsTheOriginalSet() {
        let composed = SidebarTypography.tokens(for: .medium, scale: .medium)
        #expect(composed == SidebarTypography.medium)
        #expect(composed == SidebarTypography.tokens(for: .medium))
        #expect(composed.body == Font.body)
        #expect(composed.secondary == Font.callout)
        #expect(composed.bodyPointSize == NSFont.preferredFont(forTextStyle: .body).pointSize)
        #expect(composed.secondaryPointSize == NSFont.preferredFont(forTextStyle: .callout).pointSize)
    }

    /// Large sidebar (15 / 14 / SF Mono 13, rows 28 / 32 / 25 / 30, titles 14.5 / 14) at Extra Large (× 1.3).
    @Test func largeTimesExtraLarge() {
        let set = SidebarTypography.tokens(for: .large, scale: UITextSize.extraLarge.scale)
        #expect(set.body == Font.system(size: 19.5))
        #expect(set.secondary == Font.system(size: 18))
        #expect(set.lineNumber == Font.system(size: 17, design: .monospaced))
        #expect(set.bodyPointSize == 19.5)
        #expect(set.secondaryPointSize == 18)
        #expect(set.treeRowHeight == 36)
        #expect(set.changeRowHeight == 42)
        #expect(set.findResultRowHeight == 33)
        #expect(set.findFileRowHeight == 39)
        #expect(set.tabTitlePointSize == 19)
        #expect(set.pillTitlePointSize == 18)
        #expect(set.tabTitle(selected: true, isPreview: true) == Font.system(size: 19, weight: .medium).italic())
        #expect(set.pillTitle(selected: false) == Font.system(size: 18, weight: .regular))
    }

    /// Medium sidebar at Large: the text-style fonts become system fonts of their scaled macOS sizes.
    @Test func mediumTimesLarge() {
        let set = SidebarTypography.tokens(for: .medium, scale: UITextSize.large.scale)
        #expect(set.body == Font.system(size: 15))
        #expect(set.secondary == Font.system(size: 14))
        #expect(set.lineNumber == Font.system(size: 12.5, design: .monospaced))
        #expect(set.treeRowHeight == 28)
        #expect(set.changeRowHeight == 32)
        #expect(set.tabTitlePointSize == 14.5)
    }

    /// Every token grows with the UI text size, for every sidebar size.
    @Test(arguments: SidebarTextSize.allCases)
    func everyTokenGrowsWithTheUITextSize(_ sidebar: SidebarTextSize) {
        let sets = UITextSize.allCases.map { SidebarTypography.tokens(for: sidebar, scale: $0.scale) }
        for (smaller, larger) in zip(sets, sets.dropFirst()) {
            #expect(smaller.bodyPointSize <= larger.bodyPointSize)
            #expect(smaller.secondaryPointSize <= larger.secondaryPointSize)
            #expect(smaller.treeRowHeight < larger.treeRowHeight)
            #expect(smaller.changeRowHeight < larger.changeRowHeight)
            #expect(smaller.findResultRowHeight < larger.findResultRowHeight)
            #expect(smaller.findFileRowHeight < larger.findFileRowHeight)
            #expect(smaller.tabTitlePointSize <= larger.tabTitlePointSize)
            #expect(smaller.pillTitlePointSize <= larger.pillTitlePointSize)
        }
    }
}
