import Foundation
@testable import TerminalCore
import Testing

/// Brief 49 fix round 2, S1: the scrollback's shell mark index (`TerminalScrollbackMarkIndex`). The prompt records
/// read from it equal a walk over every line (the old way) through trimming, ED 3, Clear Terminal and reflow; only a
/// reflow walks the scrollback; the records of the rows in view at 100,000 scrollback lines come within ADR 0031 D10's
/// 50 ms main-thread budget.
struct ShellPromptIndexTests {
    private static func mark(_ body: String) -> [UInt8] {
        OSCInput.bel(body)
    }

    /// Commands `range` (OSC 133 only, no nonce): a prompt, `outputLines` lines, odd ones exit 1; `D` lands on the row
    /// of the next prompt's `A`, as zsh sends them.
    private static func commands(_ range: Range<Int>, outputLines: Int = 2) -> [UInt8] {
        var bytes: [UInt8] = []
        for index in range {
            bytes += mark("133;A") + FixtureBytes.text("% cmd\(index)\r\n") + mark("133;C")
            bytes += FixtureBytes.text(String(repeating: "out\r\n", count: outputLines))
            bytes += mark("133;D;\(index % 2)")
        }
        return bytes + mark("133;A") + FixtureBytes.text("% ")
    }

    private static func emulator(lineCap: Int = 1000, columns: Int = 20, rows: Int = 5) -> TerminalEmulator {
        TerminalEmulator(
            columns: columns, rows: rows, scrollbackLineCap: lineCap,
            maxScrollbackBytes: TerminalLimits.maxScrollbackBytes, maxStyles: TerminalLimits.maxStyles
        )
    }

    /// The records by walking every scrollback line and row, as before the index.
    private static func walkedRecords(_ screen: TerminalScreen) -> [TerminalPromptRecord] {
        var fold = TerminalPromptRecordFold()
        for index in 0 ..< screen.scrollbackCount {
            _ = fold.add(screen.scrollbackLine(at: index).shellMarks, at: screen.firstLineNumber + index)
        }
        let screenFirstLine = screen.firstLineNumber + screen.scrollbackCount
        for row in 0 ..< screen.rows {
            _ = fold.add(screen.row(at: row).shellMarks, at: screenFirstLine + row)
        }
        return fold.finished()
    }

    @Test func aFeedWithoutMarksNeverWalksTheScrollback() {
        var emulator = Self.emulator()
        emulator.feed(Self.commands(0 ..< 100))
        #expect(emulator.screen.shellPromptRecords() == Self.walkedRecords(emulator.screen))
        #expect(emulator.screen.shellPromptRecords().count == 101)
        emulator.feed(FixtureBytes.text(String(repeating: "plain\r\n", count: 3000)))
        #expect(emulator.screen.scrollbackMarks.rebuildCount == 0)
        #expect(emulator.screen.scrollbackMarks.entries.isEmpty, "the cap dropped every marked line")
        #expect(emulator.screen.shellPromptRecords() == Self.walkedRecords(emulator.screen))
    }

    @Test func trimmingKeepsTheIndexInStepWithTheLines() {
        var emulator = Self.emulator()
        emulator.feed(Self.commands(0 ..< 700, outputLines: 3)) // 3500 lines through a 1000-line scrollback
        #expect(emulator.screen.firstLineNumber > 0)
        let records = emulator.screen.shellPromptRecords()
        #expect(records == Self.walkedRecords(emulator.screen))
        #expect(records.first.map { $0.promptLine >= emulator.screen.firstLineNumber } == true)
        #expect(emulator.screen.scrollbackMarks.rebuildCount == 0)
    }

    /// Brief KE-C item 3: a lower Settings length drops the marks of the lines it drops, without a walk.
    @Test func aLowerLengthKeepsTheIndexInStepWithTheLines() {
        var emulator = Self.emulator(lineCap: 3000)
        emulator.feed(Self.commands(0 ..< 700, outputLines: 3))
        let firstBefore = emulator.screen.firstLineNumber
        let countBefore = emulator.screen.scrollbackCount
        #expect(countBefore > 1000)
        emulator.setScrollbackLines(1000)
        #expect(emulator.screen.firstLineNumber == firstBefore + countBefore - 1000)
        let records = emulator.screen.shellPromptRecords()
        #expect(records == Self.walkedRecords(emulator.screen))
        #expect(records.first.map { $0.promptLine >= emulator.screen.firstLineNumber } == true)
        #expect(emulator.screen.scrollbackMarks.entries.allSatisfy { $0.line >= emulator.screen.firstLineNumber })
        #expect(emulator.screen.scrollbackMarks.rebuildCount == 0)
    }

    @Test func clearingTheScrollbackEmptiesTheIndex() {
        var emulator = Self.emulator()
        emulator.feed(Self.commands(0 ..< 50))
        emulator.feed(FixtureBytes.text("\u{1B}[3J"))
        #expect(emulator.screen.scrollbackMarks.entries.isEmpty)
        #expect(emulator.screen.shellPromptRecords() == Self.walkedRecords(emulator.screen))
        emulator.feed(Self.commands(50 ..< 60))
        #expect(emulator.screen.shellPromptRecords() == Self.walkedRecords(emulator.screen))
        emulator.clearTerminal()
        #expect(emulator.screen.shellPromptRecords() == Self.walkedRecords(emulator.screen))
    }

    @Test func onlyAReflowWalksTheScrollback() {
        var emulator = Self.emulator()
        emulator.feed(Self.commands(0 ..< 80))
        emulator.resize(columns: 20, rows: 8) // rows only: no reflow
        #expect(emulator.screen.scrollbackMarks.rebuildCount == 0)
        emulator.resize(columns: 7, rows: 8)
        #expect(emulator.screen.scrollbackMarks.rebuildCount == 1)
        #expect(emulator.screen.shellPromptRecords() == Self.walkedRecords(emulator.screen))
        emulator.resize(columns: 30, rows: 8)
        #expect(emulator.screen.scrollbackMarks.rebuildCount == 2)
        #expect(emulator.screen.shellPromptRecords() == Self.walkedRecords(emulator.screen))
    }

    @Test func recordsOfARangeAreTheRecordsWhosePromptIsInIt() {
        var emulator = Self.emulator()
        emulator.feed(Self.commands(0 ..< 60, outputLines: 4))
        let screen = emulator.screen
        let all = screen.shellPromptRecords()
        let last = screen.firstLineNumber + screen.scrollbackCount + screen.rows
        for lower in stride(from: screen.firstLineNumber, to: last, by: 7) {
            for length in [1, 5, 13] {
                let range = lower ..< lower + length
                let expected = all.filter { range.contains($0.promptLine) }
                #expect(screen.shellPromptRecords(promptLines: range) == expected, "range \(range)")
            }
        }
    }

    /// A frame's mark update reads the records of the rows in view; at 100,000 scrollback lines full of prompts it
    /// stays within the main-thread stall budget wherever the view is (top, middle, live bottom).
    @Test(.tags(.timingBudget), .runsTimingBudget)
    func recordsOfTheRowsInViewAtAFullScrollbackStayWithinTheStallBudget() {
        let rows = 50
        var emulator = TerminalEmulator(
            columns: 80, rows: rows, scrollbackLines: TerminalDefaults.maxScrollbackLines
        )
        var next = 0
        while emulator.scrollbackCount < TerminalDefaults.maxScrollbackLines {
            emulator.feed(Self.commands(next ..< next + 1000))
            next += 1000
        }
        let screen = emulator.screen
        #expect(screen.scrollbackCount == TerminalDefaults.maxScrollbackLines)
        let first = screen.firstLineNumber
        let bottom = first + screen.scrollbackCount
        let clock = ContinuousClock()
        var slowest = Duration.zero
        for top in [first, first + screen.scrollbackCount / 2, bottom] {
            for _ in 0 ..< 3 {
                var failed: [TerminalFailedPrompt] = []
                let time = clock.measure {
                    failed = TerminalCommandBlocks.failedPrompts(
                        in: screen.shellPromptRecords(promptLines: top ..< top + rows)
                    )
                }
                slowest = max(slowest, time)
                #expect(!failed.isEmpty)
            }
        }
        #expect(screen.scrollbackMarks.rebuildCount == 0)
        #expect(slowest <= .milliseconds(TerminalAmplificationPerformanceTests.stallBudgetMilliseconds))
    }
}
