import AppKit
import TerminalCore
@testable import TerminalKit
import Testing

/// Paste with the size cap and the Q11 confirmation on the real view (brief T11 B test 7, TE-IN-11), through a fake
/// confirmer and a private pasteboard.
@MainActor
@Suite(.mainActorHeavy)
struct GridPasteGuardTests {
    private static let bracketStart = Array("\u{1B}[200~".utf8)
    private static let bracketEnd = Array("\u{1B}[201~".utf8)

    @Test func bracketedMultiLinePasteIsSentWithoutAsking() throws {
        let harness = try GridMouseHarness()
        harness.feed("\u{1B}[?2004h")
        #expect(harness.view.paste(text: "a\nb") == nil)
        #expect(harness.confirmer.confirmedLineCounts.isEmpty)
        #expect(harness.bytes == Self.bracketStart + [0x61, 0x0D, 0x62] + Self.bracketEnd)
    }

    @Test func multiLinePasteWithoutBracketsAsksAndCancelSendsNothing() async throws {
        let harness = try GridMouseHarness(confirmer: FakePasteConfirmer(answer: false))
        let task = try #require(harness.view.paste(text: "ls\npwd\nwhoami"))
        await task.value
        #expect(harness.confirmer.confirmedLineCounts == [3])
        #expect(harness.bytes.isEmpty)
    }

    @Test func multiLinePasteWithoutBracketsSendsAfterYes() async throws {
        let harness = try GridMouseHarness(confirmer: FakePasteConfirmer(answer: true))
        let task = try #require(harness.view.paste(text: "a\nb\n"))
        await task.value
        #expect(harness.confirmer.confirmedLineCounts == [2])
        #expect(harness.bytes == [0x61, 0x0D, 0x62, 0x0D])
    }

    @Test func trailingLineBreakAloneIsAsked() async throws {
        let harness = try GridMouseHarness(confirmer: FakePasteConfirmer(answer: true))
        let task = try #require(harness.view.paste(text: "rm -rf build\n"))
        await task.value
        #expect(harness.confirmer.confirmedLineCounts == [1])
    }

    @Test func singleLineIsSentWithoutAsking() throws {
        let harness = try GridMouseHarness()
        #expect(harness.view.paste(text: "echo hi") == nil)
        #expect(harness.confirmer.confirmedLineCounts.isEmpty)
        #expect(harness.bytes == Array("echo hi".utf8))
    }

    @Test func overTheCapIsRefusedWhole() async throws {
        let harness = try GridMouseHarness()
        let text = String(repeating: "x", count: TerminalLimits.maxPasteBytes + 1)
        let task = try #require(harness.view.paste(text: text))
        await task.value
        #expect(harness.bytes.isEmpty)
        #expect(harness.confirmer.confirmedLineCounts.isEmpty)
        #expect(harness.confirmer.tooLargeReports.count == 1)
        #expect(harness.confirmer.tooLargeReports.first?.byteCount == TerminalLimits.maxPasteBytes + 1)
        #expect(harness.confirmer.tooLargeReports.first?.limit == TerminalLimits.maxPasteBytes)
    }

    @Test func exactlyTheCapIsSent() throws {
        let harness = try GridMouseHarness()
        let text = String(repeating: "x", count: TerminalLimits.maxPasteBytes)
        #expect(harness.view.paste(text: text) == nil)
        #expect(harness.bytes.count == TerminalLimits.maxPasteBytes)
    }

    @Test func endOfPasteInjectionIsNeutralizedInsideABracketedPaste() throws {
        let harness = try GridMouseHarness()
        harness.feed("\u{1B}[?2004h")
        harness.view.paste(text: "x\u{1B}[201~rm -rf ~\n")
        let body = Array("x[201~rm -rf ~".utf8) + [0x0D]
        #expect(harness.bytes == Self.bracketStart + body + Self.bracketEnd)
        #expect(harness.confirmer.confirmedLineCounts.isEmpty)
    }

    @Test func pasteMenuReadsThePrivatePasteboard() async throws {
        let harness = try GridMouseHarness(confirmer: FakePasteConfirmer(answer: false))
        harness.pasteboard.setString("a\nb", forType: .string)
        harness.view.paste(nil)
        for _ in 0 ..< 100 where harness.confirmer.confirmedLineCounts.isEmpty {
            await Task.yield()
        }
        #expect(harness.confirmer.confirmedLineCounts == [2])
        #expect(harness.bytes.isEmpty)
    }
}
