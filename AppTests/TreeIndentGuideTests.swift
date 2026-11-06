@testable import Kite
import Testing

struct TreeIndentGuideTests {
    @Test func guideIsCentredUnderEachAncestorsChevron() {
        // Chevron column 12 pt wide, 1 pt line: centred at 6 → leading x 5.5; one level further per 16 pt.
        #expect(TreeIndentGuide.offset(level: 0, indent: 16, chevronWidth: 12, lineWidth: 1) == 5.5)
        #expect(TreeIndentGuide.offset(level: 1, indent: 16, chevronWidth: 12, lineWidth: 1) == 21.5)
        #expect(TreeIndentGuide.offset(level: 3, indent: 16, chevronWidth: 12, lineWidth: 1) == 53.5)
    }

    @Test func usesTheLayoutTokens() {
        let expected = 2 * Layout.treeIndentPerLevel
            .base + (Layout.treeDisclosureWidth.base - Layout.treeIndentGuideWidth) / 2
        #expect(abs(TreeIndentGuide.offset(level: 2) - expected) < 0.001)
    }
}
