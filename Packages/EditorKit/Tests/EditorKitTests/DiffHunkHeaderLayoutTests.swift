import CoreGraphics
@testable import EditorKit
import Testing

/// `DiffHunkHeaderLayout`: titled chips while they fit beside the `@@` text, glyphs only otherwise, and the text cut
/// at the chips' leading edge, never under them.
struct DiffHunkHeaderLayoutTests {
    @Test func titledChipsWhenTextAndChipsFit() {
        let layout = DiffHunkHeaderLayout(textWidth: 300, visibleMaxX: 1000, fullWidth: 260, compactWidth: 70)
        #expect(!layout.isCompact)
        #expect(layout.accessoryX == 740)
        #expect(layout.accessoryWidth == 260)
        #expect(layout.textLimit == 740)
        #expect(!layout.cuts(textWidth: 300))
    }

    @Test func exactFitKeepsTitles() {
        let layout = DiffHunkHeaderLayout(textWidth: 740, visibleMaxX: 1000, fullWidth: 260, compactWidth: 70)
        #expect(!layout.isCompact)
        #expect(!layout.cuts(textWidth: 740))
    }

    /// The split, dark-vi render: a long heading in a half-width column.
    @Test func glyphsOnlyWhenTitlesWouldCoverTheText() {
        let layout = DiffHunkHeaderLayout(textWidth: 741, visibleMaxX: 1000, fullWidth: 260, compactWidth: 70)
        #expect(layout.isCompact)
        #expect(layout.accessoryX == 930)
        #expect(layout.accessoryWidth == 70)
        #expect(!layout.cuts(textWidth: 741))
    }

    @Test func textCutWhenEvenGlyphsDoNotFit() {
        let layout = DiffHunkHeaderLayout(textWidth: 980, visibleMaxX: 1000, fullWidth: 260, compactWidth: 70)
        #expect(layout.isCompact)
        #expect(layout.textLimit == 930)
        #expect(layout.cuts(textWidth: 980))
    }

    @Test func narrowColumnNeverGivesANegativeLimit() {
        let layout = DiffHunkHeaderLayout(textWidth: 400, visibleMaxX: 50, fullWidth: 260, compactWidth: 70)
        #expect(layout.isCompact)
        #expect(layout.accessoryX == -20)
        #expect(layout.textLimit == 0)
    }

    /// Scrolled sideways: the chips follow the visible edge; the text keeps its document position.
    @Test func followsTheVisibleEdge() {
        let layout = DiffHunkHeaderLayout(textWidth: 300, visibleMaxX: 1400, fullWidth: 260, compactWidth: 70)
        #expect(layout.accessoryX == 1140)
        #expect(!layout.isCompact)
    }

    @Test(arguments: [
        (5, [0, 10, 20], 0), (10, [0, 10, 20], 1), (19, [0, 10, 20], 1), (25, [0, 10, 20], 2), (2, [4, 9], 0),
    ])
    func hunkContainingRow(_ row: Int, _ hunkRows: [Int], _ expected: Int) {
        #expect(DiffHunkNavigator.hunk(containing: row, hunkRows: hunkRows) == expected)
    }

    @Test func noHunks() {
        #expect(DiffHunkNavigator.hunk(containing: 3, hunkRows: []) == nil)
    }
}
