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
        withKnownIssue(isIntermittent: true) { Issue.record("kite: \(time) (TIMINGLEAK probe)") }
        #expect(session.engine.scrollbackCount + session.engine.gridSize.rows > Self.restoredLines)
    }
}
