import CoreKit
import Foundation
@testable import Kite
import Testing

/// `RunTaskTracker` (step 47, FR-RUN-06) on a fake session: it keeps the callbacks set before it, the first finished
/// command with the task's line ends the run, another command does not, and the shell's end ends it without result.
@MainActor
struct RunTaskTrackerTests {
    private static let line = "make build"
    private static let start = Date(timeIntervalSinceReferenceDate: 800_000_000)

    private func command(_ text: String, exitStatus: Int32?) -> ShellCommand {
        ShellCommand(
            text: text, startedAt: Self.start, finishedAt: exitStatus == nil ? nil : Self.start, exitStatus: exitStatus
        )
    }

    private func makeTracker(on session: FakeTerminalSession, ends: CallRecorder<RunTaskEnd>) -> RunTaskTracker {
        let tracker = RunTaskTracker(session: session, line: Self.line, tabID: UUID()) { ends.record($0) }
        tracker.start()
        return tracker
    }

    @Test func earlierHandlersStillRunFirst() {
        let session = FakeTerminalSession()
        let order = CallRecorder<String>()
        session.onShellCommand = { _ in order.record("history") }
        session.onExit = { _ in order.record("tab") }
        let ends = CallRecorder<RunTaskEnd>()
        let tracker = makeTracker(on: session, ends: ends)
        session.simulateShellCommand(command(Self.line, exitStatus: 0))
        #expect(order.values == ["history"])
        #expect(ends.values == [.finished(exitStatus: 0)])
        session.simulateExit(.exited(0))
        #expect(order.values == ["history", "tab"], "the tab's exit handler still runs after the run ended")
        #expect(ends.values.count == 1, "a run ends once")
        _ = tracker
    }

    @Test func anotherCommandDoesNotEndTheRun() {
        let session = FakeTerminalSession()
        let ends = CallRecorder<RunTaskEnd>()
        let tracker = makeTracker(on: session, ends: ends)
        session.simulateShellCommand(command("ls", exitStatus: 0))
        #expect(ends.values.isEmpty)
        #expect(!tracker.isEnded)
        session.simulateShellCommand(command(Self.line + " ", exitStatus: 2))
        #expect(ends.values == [.finished(exitStatus: 2)])
    }

    @Test func aCommandStillRunningWhenTheShellEndedHasNoResult() {
        let session = FakeTerminalSession()
        let ends = CallRecorder<RunTaskEnd>()
        let tracker = makeTracker(on: session, ends: ends)
        session.simulateShellCommand(command(Self.line, exitStatus: nil))
        #expect(ends.values == [.endedWithoutResult])
        _ = tracker
    }

    @Test func theShellsEndEndsTheRunWithoutResult() {
        let session = FakeTerminalSession()
        let ends = CallRecorder<RunTaskEnd>()
        let tracker = makeTracker(on: session, ends: ends)
        session.simulateExit(.signaled(9))
        #expect(ends.values == [.endedWithoutResult])
        tracker.tabClosed()
        #expect(ends.values.count == 1)
    }

    @Test func statusChangesArePassedOnWhileRunning() {
        let session = FakeTerminalSession()
        let earlier = CallRecorder<ShellIntegrationStatus>()
        session.onShellIntegrationStatusChange = { earlier.record($0) }
        let ends = CallRecorder<RunTaskEnd>()
        let tracker = makeTracker(on: session, ends: ends)
        let seen = CallRecorder<ShellIntegrationStatus>()
        tracker.onStatusChange = { seen.record($0) }
        session.simulateShellIntegrationStatus(.active)
        #expect(earlier.values == [.active])
        #expect(seen.values == [.active])
    }
}
