import CoreGraphics
@testable import Kite
import Testing

/// The overflowing rail's split (UX2-16): only whole tiles, then "+N" for every open project not shown. Collapsed
/// metrics: 8 pt top padding, 40 pt tiles, 4 pt gaps, 10 pt bottom padding.
struct ProjectRailOverflowTests {
    private static func split(total: Int = 6, available: CGFloat) -> ProjectRailOverflow {
        ProjectRailOverflow(total: total, available: available, top: 8, rowHeight: 40, gap: 4, bottom: 10)
    }

    /// The tiles' bottom edge for `count` shown tiles, padding included.
    private static func needed(_ count: Int) -> CGFloat {
        8 + CGFloat(count) * 40 + CGFloat(max(count - 1, 0)) * 4 + 10
    }

    /// The `rail-overflow` render's case: room for two whole tiles and a part of a third. The third is not shown.
    @Test func aTileThatWouldBeCutIsNotShownAndCounts() {
        let split = Self.split(available: Self.needed(2) + 30)
        #expect(split == ProjectRailOverflow(shownCount: 2, hiddenCount: 4))
    }

    @Test func everyShownTileIsWholeAndEveryProjectIsCounted() {
        for available in stride(from: CGFloat(0), through: 320, by: 0.5) {
            let split = Self.split(available: available)
            #expect(split.shownCount + split.hiddenCount == 6)
            #expect(Self.needed(split.shownCount) <= available + 0.5 || split.shownCount == 0, "\(available)")
            if split.shownCount < 6 {
                #expect(Self.needed(split.shownCount + 1) > available + 0.5, "one more would be cut at \(available)")
            }
        }
    }

    @Test func anExactFitShowsTheTile() {
        #expect(Self.split(available: Self.needed(3)).shownCount == 3)
        #expect(Self.split(available: Self.needed(3) - 0.3).shownCount == 3, "rounding")
        #expect(Self.split(available: Self.needed(3) - 1).shownCount == 2)
    }

    @Test func noRoomYetShowsNoneAndCountsAll() {
        #expect(Self.split(available: 0) == ProjectRailOverflow(shownCount: 0, hiddenCount: 6))
        #expect(Self.split(total: 0, available: 100) == ProjectRailOverflow(shownCount: 0, hiddenCount: 0))
        #expect(Self.split(total: 2, available: 1000) == ProjectRailOverflow(shownCount: 2, hiddenCount: 0))
    }

    /// Review A m4: the current project's tile always shows, in the last place when it is behind "+N".
    @Test func theCurrentTileAlwaysShows() {
        let split = ProjectRailOverflow(shownCount: 3, hiddenCount: 3)
        #expect(split.shownIndices(currentIndex: 1) == [0, 1, 2], "already shown")
        #expect(split.shownIndices(currentIndex: 4) == [0, 1, 4], "in the last place, still in rail order")
        #expect(split.shownIndices(currentIndex: nil) == [0, 1, 2])
        #expect(ProjectRailOverflow(shownCount: 0, hiddenCount: 6).shownIndices(currentIndex: 4).isEmpty, "no room")
    }

    /// A drop between the shown tiles lands at the rail's slot of the tile after it.
    @Test func aDropSlotMapsToTheRailsSlot() {
        let shown = [0, 1, 4]
        let slots = (0 ... 3).map { ProjectRailOverflow.railSlot(forShownSlot: $0, shownIndices: shown) }
        #expect(slots == [0, 1, 4, 5])
        #expect(ProjectRailOverflow.railSlot(forShownSlot: 2, shownIndices: [0, 1, 2]) == 2, "a prefix keeps its slots")
    }
}
