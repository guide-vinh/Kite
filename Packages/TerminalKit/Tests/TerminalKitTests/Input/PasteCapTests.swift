import AppKit
import CoreKit
import Foundation
import TerminalCore
@testable import TerminalKit
import Testing

/// Step 50 A13, FR-TERM-71: the paste cap (`TerminalLimits.maxPasteBytes`, 8 MiB after encoding) on both engines,
/// one byte below, at and one byte above it, bracketed and not (single-line text, so no question is asked). Below and
/// at the cap every byte goes to the program; above it nothing does and the over-limit notice is shown once (a fake
/// confirmer). The Kite engine through `paste(text:)`, which ⌘V calls; SwiftTerm through ⌘V with a private pasteboard.
/// The PTY writer side is `PasteCapWriterTests`.
@MainActor
@Suite(.mainActorHeavy)
struct PasteCapTests {
    /// Encoded bytes relative to the cap, and whether such a paste is refused.
    nonisolated static let sizes: [(delta: Int, refused: Bool)] = [(-1, false), (0, false), (1, true)]
    static let bracketBytes = 12
    /// How long the SwiftTerm notice task may take to report (it runs in an unstructured task).
    static let reportTimeout: Duration = .seconds(5)
    static let reportPoll: Duration = .milliseconds(10)

    /// Single-line text whose encoded paste is `cap + delta` bytes.
    static func text(delta: Int, bracketed: Bool) -> String {
        String(repeating: "x", count: TerminalLimits.maxPasteBytes + delta - (bracketed ? bracketBytes : 0))
    }

    @Test(arguments: [false, true])
    func kiteEngineSendsUpToTheCapAndRefusesAbove(bracketed: Bool) async throws {
        for size in Self.sizes {
            let harness = try GridMouseHarness()
            if bracketed {
                harness.feed("\u{1B}[?2004h")
            }
            let task = harness.view.paste(text: Self.text(delta: size.delta, bracketed: bracketed))
            await task?.value
            let expected = TerminalLimits.maxPasteBytes + size.delta
            #expect(harness.bytes.count == (size.refused ? 0 : expected), "delta \(size.delta)")
            #expect(harness.confirmer.tooLargeReports.map(\.byteCount) == (size.refused ? [expected] : []))
            #expect(harness.confirmer.confirmedLineCounts.isEmpty)
        }
    }

    @Test(arguments: [false, true])
    func swiftTermSendsUpToTheCapAndRefusesAbove(bracketed: Bool) async throws {
        for size in Self.sizes {
            let harness = try TerminalInputHarness(mode: .legacy)
            let confirmer = FakePasteConfirmer()
            harness.session.pasteConfirmer = confirmer
            let view = harness.session.terminalView
            view.transfer.isAccepting = { true } // The harness starts no shell (as `TransferEngineHarness`).
            let pasteboard = TransferPasteboard.make()
            defer { pasteboard.releaseGlobally() }
            view.transfer.pasteboard = pasteboard
            if bracketed {
                harness.feed("\u{1B}[?2004h")
            }
            pasteboard.clearContents()
            pasteboard.setString(Self.text(delta: size.delta, bracketed: bracketed), forType: .string)
            view.paste(view)
            let expected = TerminalLimits.maxPasteBytes + size.delta
            if size.refused {
                try await Self.waitForReport(confirmer)
            }
            #expect(harness.bytes.count == (size.refused ? 0 : expected), "delta \(size.delta)")
            #expect(confirmer.tooLargeReports.map(\.byteCount) == (size.refused ? [expected] : []))
            #expect(confirmer.tooLargeReports.allSatisfy { $0.limit == TerminalLimits.maxPasteBytes })
        }
    }

    private static func waitForReport(_ confirmer: FakePasteConfirmer) async throws {
        let deadline = ContinuousClock.now + reportTimeout
        while confirmer.tooLargeReports.isEmpty, ContinuousClock.now < deadline {
            try await Task.sleep(for: reportPoll)
        }
    }
}
