import AppKit
@testable import TerminalKit
import Testing

/// Brief KE-A: keeping a selection costs the selected lines a frame may have changed, not the selection. A Select All
/// over a large scrollback reads at most the screen's rows per frame (`TerminalSelectionSnapshot.linesRead`).
@MainActor
struct GridSelectionCostTests {
    private static let scrollbackLines = 20000

    @Test func selectAllOverALargeScrollbackStaysCheap() throws {
        let harness = try GridMouseHarness(scrollbackLines: Self.scrollbackLines)
        harness.feed((0 ..< Self.scrollbackLines).map { "line \($0)\r\n" }.joined() + "tail")
        harness.view.selectAll(nil)
        let rows = harness.gridRows
        let taken = try #require(harness.view.selectionSnapshot)
        #expect(taken.linesRead <= rows)
        for _ in 0 ..< 3 {
            harness.feed("\r\u{1B}[2Ktail")
            #expect(harness.view.selection != nil)
            #expect((harness.view.selectionSnapshot?.linesRead ?? .max) <= rows)
        }
        harness.feed("\r\nnew line")
        #expect(harness.view.selection != nil)
        #expect((harness.view.selectionSnapshot?.linesRead ?? .max) <= rows)
        #expect(harness.copiedText()?.hasPrefix("line ") == true)
    }
}
