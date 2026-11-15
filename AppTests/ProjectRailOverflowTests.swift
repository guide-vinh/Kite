import CoreGraphics
@testable import Kite
import Testing

/// The overflowing rail's "+N" count (UX2-16): the tiles not shown in full in the scroll view's visible band.
struct ProjectRailOverflowTests {
    /// Six collapsed rows: 8 pt top padding, 40 pt rows, 4 pt gaps → rows at 8…48, 52…92, 96…136, 140…180, …
    private let frames = ProjectRailDropTarget.rowFrames(count: 6, top: 8, rowHeight: 40, gap: 4)

    @Test func everyRowFitsCountsNone() {
        #expect(ProjectRailOverflow.hiddenCount(rowFrames: frames, visibleTop: 0, visibleHeight: 400) == 0)
    }

    /// The `rail-overflow` render's case: room for three tiles at the top, three more below.
    @Test func rowsBelowTheBandAreHidden() {
        #expect(ProjectRailOverflow.hiddenCount(rowFrames: frames, visibleTop: 0, visibleHeight: 140) == 3)
    }

    @Test func aRowCutByTheBottomEdgeCountsAsHidden() {
        #expect(ProjectRailOverflow.hiddenCount(rowFrames: frames, visibleTop: 0, visibleHeight: 120) == 4)
    }

    @Test func aRowEndingOnTheEdgeAfterRoundingCountsAsShown() {
        #expect(ProjectRailOverflow.hiddenCount(rowFrames: frames, visibleTop: 0, visibleHeight: 135.7) == 3)
    }

    @Test func afterScrollingDownTheRowsAboveAreHidden() {
        // Scrolled 92 pt: the band 92…232 shows rows 3, 4 and 5 (96…136, 140…180, 184…224).
        #expect(ProjectRailOverflow.hiddenCount(rowFrames: frames, visibleTop: 92, visibleHeight: 140) == 3)
        // Scrolled 60 pt (band 60…200): row 0 above, row 1 (52…92) cut at the top, row 4 (184…224) cut at the
        // bottom, row 5 below; rows 2 and 3 shown.
        #expect(ProjectRailOverflow.hiddenCount(rowFrames: frames, visibleTop: 60, visibleHeight: 140) == 4)
    }

    @Test func noViewportYetHidesEveryRow() {
        #expect(ProjectRailOverflow.hiddenCount(rowFrames: frames, visibleTop: 0, visibleHeight: 0) == 6)
        #expect(ProjectRailOverflow.hiddenCount(rowFrames: [], visibleTop: 0, visibleHeight: 100) == 0)
    }
}
