@testable import TerminalCore
import Testing

/// Brief T18 fix round 1, item 1 (SEC-03): the work bound of `TerminalEmulator.feed(_:workBudget:)`. Every
/// amplifying operation counts its cells; a bounded feed stops once it did its budget, and feeding the rest gives
/// exactly the state of one unbounded feed. Deterministic counts, no timing.
struct FeedWorkBoundTests {
    private typealias Input = ScreenInput
    private static let columns = 40
    private static let rows = 10
    private static let screenCells = columns * rows
    private static let smallBudget = columns

    /// One copy of each amplifying sequence (counts far over the screen) with a DSR query, so replies are compared
    /// too.
    private static let amplifying: [[UInt8]] = [
        Input.text("a") + Input.csi("65535b"),
        Input.csi("4h") + Input.text("b") + Input.csi("65535b") + Input.csi("4l"),
        Input.csi("65535S"), Input.csi("65535T"), Input.csi("65535L"), Input.csi("65535M"),
        Input.csi("65535@"), Input.csi("65535P"), Input.csi("65535X"), Input.csi("2J"), Input.csi("2K"),
        Input.esc("#8"), Input.text("\n\n\n\n\n\n\n\n\n\n\n"), Input.esc("c"),
        Input.csi("?1049h") + Input.csi("?1049l"),
    ]

    private static func emulator() -> TerminalEmulator {
        TerminalEmulator(
            columns: columns,
            rows: rows,
            scrollbackLineCap: 1000,
            maxScrollbackBytes: 1 << 20,
            maxStyles: TerminalLimits.maxStyles
        )
    }

    @Test(arguments: amplifying.indices)
    func boundedFeedsResumeToTheStateOfOneFeed(_ index: Int) {
        let input = Input.text("x") + Input.csi("5;3H") + (0 ..< 6).flatMap { _ in Self.amplifying[index] }
            + Input.csi("6n")
        var whole = Self.emulator()
        whole.feed(input)
        var bounded = Self.emulator()
        var start = 0
        var calls = 0
        while start < input.count {
            let parsed = input[start...].withUnsafeBufferPointer { bounded.feed($0, workBudget: Self.smallBudget) }
            #expect(parsed >= 1)
            #expect(bounded.lastFeedWork <= Self.smallBudget
                + TerminalScreen.maxSequenceWork(columns: Self.columns, rows: Self.rows))
            start += parsed
            calls += 1
        }
        #expect(calls > 1, "the budget cut the input")
        #expect(TerminalScreenSnapshot.text(of: bounded.screen, includeScrollback: true)
            == TerminalScreenSnapshot.text(of: whole.screen, includeScrollback: true))
        #expect(bounded.takeReplies() == whole.takeReplies())
    }

    /// The work each operation counts, on a 40 × 10 screen with the cursor at the top left.
    @Test(arguments: [
        (Input.csi("2J"), screenCells), (Input.csi("2K"), columns), (Input.csi("65535X"), columns),
        (Input.csi("65535S"), screenCells), (Input.csi("65535T"), screenCells), (Input.csi("65535L"), screenCells),
        (Input.csi("65535M"), screenCells), (Input.esc("#8"), screenCells), (Input.esc("c"), 2 * screenCells),
        (Input.csi("65535@"), 2 * columns), (Input.csi("65535P"), 2 * columns),
        // `a`, then 400 repeats: 401 cells written and one row scrolled.
        (Input.text("a") + Input.csi("65535b"), screenCells + 1 + columns),
    ])
    func operationsCountTheirWork(input: [UInt8], work: Int) {
        var emulator = Self.emulator()
        let parsed = input.withUnsafeBufferPointer { emulator.feed($0, workBudget: Int.max) }
        #expect(parsed == input.count)
        #expect(emulator.lastFeedWork == work)
    }

    /// The budget is checked after every byte: a feed of ED 2 twice with a budget of one screen stops after the first.
    @Test func feedStopsRightAfterTheSequenceThatSpentTheBudget() {
        var emulator = Self.emulator()
        let input = Input.csi("2J") + Input.csi("2J")
        let parsed = input.withUnsafeBufferPointer { emulator.feed($0, workBudget: Self.screenCells) }
        #expect(parsed == Input.csi("2J").count)
        #expect(emulator.lastFeedWork == Self.screenCells)
    }

    /// In insert mode every repeated character shifts its row: REP stops after `maxRepeatWorkScreens` screens of
    /// work instead of shifting about `screenCells × columns` cells.
    @Test func repeatInInsertModeStopsAtItsWorkCap() {
        var emulator = Self.emulator()
        let input = Input.csi("4h") + Input.text("a") + Input.csi("65535b")
        _ = input.withUnsafeBufferPointer { emulator.feed($0, workBudget: Int.max) }
        let cap = TerminalLimits.maxRepeatWorkScreens * Self.screenCells
        #expect(emulator.lastFeedWork >= cap)
        #expect(emulator.lastFeedWork <= TerminalScreen.maxSequenceWork(columns: Self.columns, rows: Self.rows)
            + Self.columns + 1)
    }

    /// In replace mode a REP of a whole screen of wide characters (the most work a REP under its count cap does)
    /// is not cut by the work cap.
    @Test func wideRepeatOfAScreenIsNotCut() {
        var emulator = Self.emulator()
        emulator.feed(Input.csi("\(Self.rows);\(Self.columns)H") + Input.text("中")
            + Input.csi("\(TerminalLimits.maxRepeatCount(columns: Self.columns, rows: Self.rows))b"))
        var reference = Self.emulator()
        reference.feed(Input.csi("\(Self.rows);\(Self.columns)H")
            + Input.text(String(repeating: "中", count: Self.screenCells + 1)))
        #expect(TerminalScreenSnapshot.text(of: emulator.screen, includeScrollback: true)
            == TerminalScreenSnapshot.text(of: reference.screen, includeScrollback: true))
    }
}
