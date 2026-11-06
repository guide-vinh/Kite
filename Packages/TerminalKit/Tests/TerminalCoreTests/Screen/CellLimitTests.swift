@testable import TerminalCore
import Testing

/// Limits audit (brief T18 B, TE-SEC-06): the cluster cap and the REP cap at the limit and one over.
struct CellLimitTests {
    private typealias Input = ScreenInput
    private static let mark = "\u{301}"

    /// `e` followed by `marks` combining acute accents, on a 10×2 screen: the scalars stored in cell (0, 0).
    private static func clusterScalars(marks: Int) -> [Unicode.Scalar] {
        var emulator = TerminalEmulator(columns: 10, rows: 2)
        emulator.feed(Input.text("e" + String(repeating: mark, count: marks)))
        let row = emulator.screen.grid[0]
        return row.characters(of: row.cells[0])
    }

    @Test func clusterAtTheCapKeepsEveryScalar() {
        let scalars = Self.clusterScalars(marks: TerminalLimits.maxScalarsPerCell - 1)
        #expect(scalars.count == TerminalLimits.maxScalarsPerCell)
    }

    @Test func clusterOverTheCapDropsTheExtraScalars() {
        for extra in [1, TerminalLimits.maxScalarsPerCell] {
            let scalars = Self.clusterScalars(marks: TerminalLimits.maxScalarsPerCell - 1 + extra)
            #expect(scalars.count == TerminalLimits.maxScalarsPerCell)
            #expect(scalars.first == "e")
        }
    }

    /// On a 1×1 screen the REP cap is one repeat: each repeat wraps and scrolls one line into the scrollback, so
    /// the scrollback counts the repeats actually done.
    @Test(arguments: [(1, 1), (2, 1), (TerminalLimits.maxParameterValue, 1)])
    func repeatCountIsCappedAtTheScreenSize(count: Int, expectedLines: Int) {
        var emulator = TerminalEmulator(columns: 1, rows: 1)
        emulator.feed(Input.text("a") + Input.csi("\(count)b"))
        #expect(emulator.scrollbackCount == expectedLines)
    }

    /// On a 4×3 screen (cap 12) a REP of 11 fills the screen without scrolling; 12 (at the cap) and anything over it
    /// print 13 characters in all, one line into the scrollback.
    @Test(arguments: [(11, 0), (12, 1), (13, 1), (TerminalLimits.maxParameterValue, 1)])
    func repeatOnALargerScreen(count: Int, expectedLines: Int) {
        var emulator = TerminalEmulator(columns: 4, rows: 3)
        emulator.feed(Input.text("a") + Input.csi("\(count)b"))
        #expect(emulator.scrollbackCount == expectedLines)
    }
}
