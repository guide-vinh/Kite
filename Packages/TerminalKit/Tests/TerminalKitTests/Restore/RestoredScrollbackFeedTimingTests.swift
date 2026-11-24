import AppKit
import CoreKit
import Foundation
@testable import TerminalKit
import Testing

/// Brief 49 fix round 2, N5: a restored tab's saved output at its largest (256 KiB, the App's
/// `Limits.maxRestoredScrollbackBytes`, 2,000 lines) is fed without stalling the main thread past ADR 0031 D10's 50 ms.
@MainActor
struct RestoredScrollbackFeedTimingTests {
    /// ADR 0031 D10: the main thread never stalls longer than this.
    static let stallBudget = Duration.milliseconds(50)
    /// The App's `Limits.maxRestoredScrollbackBytes` and `Limits.maxRestoredScrollbackLines`.
    static let restoredBytes = 256 * 1024
    static let restoredLines = 2000
    /// When the text was saved: 11 Nov 2026, 09:41 UTC.
    static let savedAt = Date(timeIntervalSince1970: 1_794_390_060)

    /// 2,000 lines of mixed text (ASCII, Vietnamese, CJK), 256 KiB in all.
    static var savedText: String {
        let pattern = "ls -la build/output Tiếng Việt 日本語 "
        let lineBytes = restoredBytes / restoredLines - 1
        var line = ""
        while line.utf8.count + pattern.utf8.count <= lineBytes {
            line += pattern
        }
        line += String(repeating: "x", count: lineBytes - line.utf8.count)
        return (0 ..< restoredLines).map { _ in line }.joined(separator: "\n")
    }

    static func configuration(in directory: URL) throws -> TerminalConfiguration {
        let base = try TerminalTestSupport.isolatedConfiguration(
            directory: directory, shell: TerminalTestSupport.systemShell()
        )
        return TerminalConfiguration(
            workingDirectory: base.workingDirectory, shellEnvironment: base.shellEnvironment,
            fontName: base.fontName, fontSize: base.fontSize, environmentOverrides: base.environmentOverrides,
            restoredScrollback: TerminalSavedScrollback(text: savedText, savedAt: savedAt)
        )
    }

    @Test func theSavedTextIsAsLargeAsTheLimits() {
        let size = Self.savedText.utf8.count
        #expect(size <= Self.restoredBytes && size > Self.restoredBytes - Self.restoredLines, "\(size) bytes")
        #expect(Self.savedText.split(separator: "\n").count == Self.restoredLines)
    }

    /// Kite's engine parses 256 KiB within the budget on the main thread (bounded lock holds, ADR 0031 D2).
    @Test(.tags(.timingBudget), .runsTimingBudget) func kiteFeedsTheLargestRestoreWithinTheBudget() throws {
        let directory = try TerminalTestSupport.makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) } // test cleanup; failure is harmless
        let session = try KiteSessionTestSupport.makeSession(Self.configuration(in: directory))
        let time = ContinuousClock().measure { session.feedRestoredScrollback() }
        #expect(time <= Self.stallBudget, "kite: \(time)")
        #expect(session.engine.scrollbackCount + session.engine.gridSize.rows > Self.restoredLines)
    }

    /// SwiftTerm: one slice per main-actor turn; the slowest turn (the synchronous first slice, and every later one
    /// fed the same way) stays within the budget, and every byte arrives.
    @Test(.tags(.timingBudget), .runsTimingBudget)
    func swiftTermFeedsTheLargestRestoreInTurnsWithinTheBudget() async throws {
        let directory = try TerminalTestSupport.makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) } // test cleanup; failure is harmless
        let session = try TerminalTestSupport.makeSession(Self.configuration(in: directory))
        session.terminalView.setFrameSize(NSSize(width: 900, height: 420))
        let bytes = session.restoredScrollbackBytes
        let slices = SwiftTermRestoredFeed.slices(of: bytes)
        #expect(slices.count > 1)
        #expect(Array(slices.joined()) == bytes)
        let clock = ContinuousClock()
        let first = clock.measure { session.feedRestoredScrollback() }
        #expect(first <= Self.stallBudget, "first turn: \(first)")
        let probe = try TerminalTestSupport.makeSession(Self.configuration(in: directory))
        probe.terminalView.setFrameSize(NSSize(width: 900, height: 420))
        var slowest = Duration.zero
        for slice in slices {
            slowest = max(slowest, clock.measure { probe.terminalView.feed(byteArray: slice) })
        }
        #expect(slowest <= Self.stallBudget, "slowest slice: \(slowest)")
        let view = try #require(session.kiteView)
        let done = try await TerminalTestSupport.waitUntil { !view.holdsOutput }
        #expect(done, "every slice was fed")
    }

    /// The shell's output that arrives while the slices are fed comes after them, below the separator.
    @Test func theShellsOutputWaitsForTheRestoredText() async throws {
        let directory = try TerminalTestSupport.makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) } // test cleanup; failure is harmless
        let session = try TerminalTestSupport.makeSession(Self.configuration(in: directory))
        session.terminalView.setFrameSize(NSSize(width: 900, height: 420))
        let view = try #require(session.kiteView)
        var outputs = 0
        view.onOutput = { outputs += 1 }
        session.feedRestoredScrollback()
        view.dataReceived(slice: Array("PROMPT$ ".utf8)[...])
        #expect(outputs == 0, "held while the restore is fed")
        let released = try await TerminalTestSupport.waitUntil { !view.holdsOutput }
        try #require(released)
        #expect(outputs == 1)
        let text = await session.scrollbackText(maxLines: 10, maxBytes: 10000)
        let lines = text.split(separator: "\n").map(String.init)
        #expect(lines.last == "PROMPT$", "the prompt is the last line: \(lines.suffix(3))")
        #expect(lines.dropLast().last?.contains("2026") == true, "the separator is right above it")
    }

    @Test func slicesEndAfterALineBreakOrACharacterBoundary() {
        let text = Array("ab\ncd\nefgh".utf8)
        #expect(SwiftTermRestoredFeed.slices(of: text, maxBytes: 4).map { String(decoding: $0, as: UTF8.self) }
            == ["ab\n", "cd\n", "efgh"])
        let wide = Array("日本語".utf8) // three bytes each
        #expect(SwiftTermRestoredFeed.slices(of: wide, maxBytes: 4).map { String(decoding: $0, as: UTF8.self) }
            == ["日", "本", "語"])
        #expect(SwiftTermRestoredFeed.slices(of: [], maxBytes: 4).isEmpty)
    }
}
