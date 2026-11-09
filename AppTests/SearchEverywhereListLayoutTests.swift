import CoreGraphics
@testable import Kite
import Testing

/// Step 37 item 6: where the All list ends when a section's header would otherwise sit alone at its bottom edge.
struct SearchEverywhereListLayoutTests {
    private let scale = UIScale.medium
    private var inset: CGFloat {
        scale.length(Layout.popupRowInset)
    }

    private var header: CGFloat {
        scale.length(Layout.searchEverywhereSectionHeaderHeight)
    }

    private var row: CGFloat {
        scale.length(Layout.quickOpenRowHeight)
    }

    private var secondHeaderTop: CGFloat {
        inset + header + row * 4
    }

    private func height(_ maxHeight: CGFloat, _ rowCounts: [Int]) -> CGFloat {
        SearchEverywhereListLayout.height(fitting: maxHeight, rowCounts: rowCounts, scale: scale)
    }

    @Test func anEdgeBetweenAHeaderAndItsFirstRowEndsAboveTheHeader() {
        #expect(height(secondHeaderTop + header, [4, 4]) == secondHeaderTop)
        #expect(height(secondHeaderTop + header + row - 1, [4, 4]) == secondHeaderTop)
    }

    @Test func roomForTheHeaderAndItsFirstRowKeepsTheBudget() {
        let exact = secondHeaderTop + header + row
        #expect(height(exact, [4, 4]) == exact)
        #expect(height(exact + 20, [4, 4]) == exact + 20)
    }

    @Test func anEdgeAboveTheHeaderKeepsTheBudget() {
        #expect(height(secondHeaderTop, [4, 4]) == secondHeaderTop)
        #expect(height(secondHeaderTop - 10, [4, 4]) == secondHeaderTop - 10)
    }

    @Test func theFirstSectionCannotShowARowSoNoHeaderShows() {
        #expect(height(inset + header, [4]) == inset)
    }

    @Test func anEmptySectionTakesNoRoom() {
        #expect(height(inset + header + row * 4 + header, [0, 4, 4]) == inset + header + row * 4)
    }

    @Test func noSectionsKeepTheBudget() {
        #expect(height(100, []) == 100)
    }
}
