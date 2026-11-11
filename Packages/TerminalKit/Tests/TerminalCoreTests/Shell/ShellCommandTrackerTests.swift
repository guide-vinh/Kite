import Foundation
@testable import TerminalCore
import Testing

/// `ShellCommandTracker` (brief 49 Peer 1): E → C → D gives one command; other orders give none or the right one.
struct ShellCommandTrackerTests {
    private static let start = Date(timeIntervalSinceReferenceDate: 1000)

    private static func time(_ seconds: Double) -> Date {
        start.addingTimeInterval(seconds)
    }

    /// Feeds `marks` at one second apart; returns every command reported.
    private static func run(
        _ marks: [ShellIntegrationMark],
        tracker: inout ShellCommandTracker
    ) -> [ShellCommandRecord] {
        marks.enumerated().compactMap { index, mark in tracker.handle(mark, at: time(Double(index))) }
    }

    @Test func lineThenStartThenFinishIsOneCommand() {
        var tracker = ShellCommandTracker()
        let commands = Self.run(
            [.promptStart, .commandLine("echo hi"), .commandStart, .commandFinished(exit: 0), .promptStart],
            tracker: &tracker
        )
        #expect(commands == [
            ShellCommandRecord(text: "echo hi", startedAt: Self.time(2), finishedAt: Self.time(3), exitStatus: 0),
        ])
    }

    @Test func finishWithoutLineGivesNothing() {
        var tracker = ShellCommandTracker()
        #expect(Self.run([.commandStart, .commandFinished(exit: 1), .commandFinished(exit: 2)], tracker: &tracker)
            .isEmpty)
    }

    @Test func secondLineBeforeFinishReplacesTheFirst() {
        var tracker = ShellCommandTracker()
        let commands = Self.run(
            [.commandLine("first"), .commandLine("second"), .commandStart, .commandFinished(exit: 3)],
            tracker: &tracker
        )
        #expect(commands.map(\.text) == ["second"])
        #expect(commands.first?.exitStatus == 3)
    }

    @Test func shellEndingAfterStartReportsTheCommandWithoutStatus() {
        var tracker = ShellCommandTracker()
        #expect(Self.run([.commandLine("sleep 100"), .commandStart], tracker: &tracker).isEmpty)
        #expect(tracker.shellEnded() == ShellCommandRecord(
            text: "sleep 100", startedAt: Self.time(1), finishedAt: nil, exitStatus: nil
        ))
        #expect(tracker.shellEnded() == nil)
    }

    @Test func shellEndingWithNothingPendingReportsNothing() {
        var tracker = ShellCommandTracker()
        _ = Self.run([.commandLine("ls"), .commandStart, .commandFinished(exit: 0)], tracker: &tracker)
        #expect(tracker.shellEnded() == nil)
    }

    @Test func aLineStartingWithASpaceIsNeverReported() {
        var tracker = ShellCommandTracker()
        let commands = Self.run(
            [.commandLine("visible"), .commandLine(" secret"), .commandStart, .commandFinished(exit: 0)],
            tracker: &tracker
        )
        #expect(commands.isEmpty)
        #expect(tracker.shellEnded() == nil)
    }

    @Test func multiLineCommandTextIsKeptExactly() {
        var tracker = ShellCommandTracker()
        let text = "for name in a b; do\n  echo $name\ndone"
        let commands = Self.run([.commandLine(text), .commandStart, .commandFinished(exit: 0)], tracker: &tracker)
        #expect(commands.map(\.text) == [text])
    }

    @Test func finishWithoutStartUsesTheLineTimeAsStart() {
        var tracker = ShellCommandTracker()
        let commands = Self.run([.commandLine("true"), .commandFinished(exit: nil)], tracker: &tracker)
        #expect(commands == [
            ShellCommandRecord(text: "true", startedAt: Self.time(0), finishedAt: Self.time(1), exitStatus: nil),
        ])
    }
}
