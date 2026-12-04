import AppKit
import CoreKit
import Foundation
import TerminalCore
@testable import TerminalKit
import Testing

/// Step 50 A13, FR-TERM-71: the paste cap (`TerminalLimits.maxPasteBytes`, 8 MiB after encoding) on both engines,
/// one byte below, at and one byte above it, bracketed and not (single-line text, so no question is asked). Below and
/// at the cap every byte goes to the program; above it nothing does and the over-limit notice is shown once (a fake
/// confirmer). The Kite engine through `paste(text:)`, which ⌘V calls.
/// The PTY writer side is `PasteCapWriterTests`.
@MainActor
@Suite(.mainActorHeavy)
struct PasteCapTests {
    /// Encoded bytes relative to the cap, and whether such a paste is refused.
    nonisolated static let sizes: [(delta: Int, refused: Bool)] = [(-1, false), (0, false), (1, true)]
    static let bracketBytes = 12
    /// How long the notice task may take to report (it runs in an unstructured task).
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

    private static func waitForReport(_ confirmer: FakePasteConfirmer) async throws {
        let deadline = ContinuousClock.now + reportTimeout
        while confirmer.tooLargeReports.isEmpty, ContinuousClock.now < deadline {
            try await Task.sleep(for: reportPoll)
        }
    }
}
