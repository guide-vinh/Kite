@testable import TerminalCore
import Testing

/// The command-block rules on prompt records (brief 49 Peer 4, FR-TERM-22/23/24/27): jump targets, the last finished
/// command's rows, failed prompts and the line Clear Terminal keeps. Pure.
struct TerminalCommandBlocksTests {
    private static let records = [
        TerminalPromptRecord(promptLine: 2, commandStartLine: 3, commandFinishedLine: 5, exitStatus: 0),
        TerminalPromptRecord(promptLine: 5, commandStartLine: 6, commandFinishedLine: 7, exitStatus: 1),
        TerminalPromptRecord(promptLine: 7, commandStartLine: 8, commandFinishedLine: 8, exitStatus: 130),
        TerminalPromptRecord(promptLine: 8),
    ]

    @Test func previousJumpsWalkUpAndStopAtTheFirstPrompt() {
        var top = 20
        var visited: [Int] = []
        while let target = TerminalCommandBlocks.jumpTarget(from: top, older: true, in: Self.records) {
            visited.append(target)
            top = target
        }
        #expect(visited == [8, 7, 5, 2])
        #expect(TerminalCommandBlocks.jumpTarget(from: 2, older: true, in: Self.records) == nil)
    }

    @Test func nextJumpsWalkDownAndStopAtTheLastPrompt() {
        var top = 0
        var visited: [Int] = []
        while let target = TerminalCommandBlocks.jumpTarget(from: top, older: false, in: Self.records) {
            visited.append(target)
            top = target
        }
        #expect(visited == [2, 5, 7, 8])
        #expect(TerminalCommandBlocks.jumpTarget(from: 8, older: false, in: Self.records) == nil)
    }

    @Test func aTopRowOnAPromptJumpsPastIt() {
        #expect(TerminalCommandBlocks.jumpTarget(from: 5, older: true, in: Self.records) == 2)
        #expect(TerminalCommandBlocks.jumpTarget(from: 5, older: false, in: Self.records) == 7)
        #expect(TerminalCommandBlocks.jumpTarget(from: 6, older: true, in: Self.records) == 5)
    }

    @Test func noRecordsNoJump() {
        #expect(TerminalCommandBlocks.jumpTarget(from: 3, older: true, in: []) == nil)
        #expect(TerminalCommandBlocks.jumpTarget(from: 3, older: false, in: []) == nil)
    }

    @Test func lastOutputIsTheLastFinishedCommandsRows() {
        #expect(TerminalCommandBlocks.lastOutputLines(in: Self.records) == 8 ..< 8) // printed nothing
        #expect(TerminalCommandBlocks.lastOutputLines(in: Array(Self.records.prefix(2))) == 6 ..< 7)
    }

    @Test func aRunningCommandIsNotLast() {
        let running = Array(Self.records.prefix(2)) + [TerminalPromptRecord(promptLine: 7, commandStartLine: 8)]
        #expect(TerminalCommandBlocks.lastOutputLines(in: running) == 6 ..< 7)
    }

    @Test func aFinishedCommandWhoseStartLeftTheBufferHasNoOutput() {
        let trimmed = [TerminalPromptRecord(promptLine: 0, commandFinishedLine: 4, exitStatus: 0)]
        #expect(TerminalCommandBlocks.lastOutputLines(in: trimmed) == nil)
        #expect(TerminalCommandBlocks.lastOutputLines(in: [TerminalPromptRecord(promptLine: 1)]) == nil)
    }

    @Test func failedPromptsAreTheNonZeroOnes() {
        #expect(TerminalCommandBlocks.failedPrompts(in: Self.records) == [
            TerminalFailedPrompt(line: 5, exitStatus: 1), TerminalFailedPrompt(line: 7, exitStatus: 130),
        ])
        #expect(TerminalCommandBlocks.failedPrompts(in: [Self.records[0]]).isEmpty)
    }

    @Test func clearKeepsAnIdlePromptOnScreenElseTheCursorLine() {
        let idle = [TerminalPromptRecord(promptLine: 10)]
        #expect(TerminalCommandBlocks.clearKeptLine(cursorLine: 11, screenFirstLine: 8, records: idle) == 10)
        // The prompt is above the screen, below the cursor, or its command runs: the cursor's line.
        #expect(TerminalCommandBlocks.clearKeptLine(cursorLine: 11, screenFirstLine: 10, records: idle) == 10)
        #expect(TerminalCommandBlocks.clearKeptLine(cursorLine: 11, screenFirstLine: 11, records: idle) == 11)
        #expect(TerminalCommandBlocks.clearKeptLine(cursorLine: 9, screenFirstLine: 8, records: idle) == 9)
        let running = [TerminalPromptRecord(promptLine: 10, commandStartLine: 11)]
        #expect(TerminalCommandBlocks.clearKeptLine(cursorLine: 14, screenFirstLine: 8, records: running) == 14)
        #expect(TerminalCommandBlocks.clearKeptLine(cursorLine: 3, screenFirstLine: 0, records: []) == 3)
    }
}
