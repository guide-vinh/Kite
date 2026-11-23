import CoreKit
import Darwin
import Foundation
@testable import TerminalKit
import Testing

/// TE-PTY-10 / ADR 0018: exit detected once, reaped once through `ChildProcessReaper`, non-blocking `terminate()`,
/// `deinit` cleanup without `onExit`; no descriptor or reader thread left behind.
struct PseudoTerminalExitTests {
    /// Iterations of the terminate-vs-exit race.
    private static let raceIterations = 20

    /// The shell waits for one line of input before it prints and exits, so the descriptors are watched while they
    /// are still open. Without that gate the whole exit path (reap, reader end, master closed) can finish before
    /// `watchAll` runs, and watching a closed descriptor fails (`EBADF`) or, worse, watches another test's
    /// descriptor that reused the number.
    @Test func naturalExitFiresOnExitOnceWithStatus() async throws {
        let environment = try await PTYTestEnvironment()
        defer { environment.removeDirectory() }
        let recorder = PseudoTerminalRecorder()
        let watch = try PTYDescriptorWatch()
        let script = "read go; echo READY_$((6*7)); exit 3"
        let terminal = try await recorder.start(environment.shellCommand(script))
        try watch.watchAll(of: terminal)
        try terminal.write(Array(PTYTestBytes.returnKey.utf8))

        let exited = try await recorder.waitForExit()
        #expect(exited)
        #expect(recorder.exits == [.exited(3)])
        #expect(recorder.output.contains("READY_42"))
        #expect(PseudoTerminalRecorder.isReaped(terminal.pid))
        #expect(!terminal.isRunning)
        let released = try await recorder.waitUntil { terminal.reader.hasEnded && watch.openDescriptors().isEmpty }
        #expect(released, "still open: \(watch.openDescriptors())")
        try await Task.sleep(for: PTYTestTiming.settleInterval)
        #expect(recorder.exits.count == 1)
    }

    @Test(.tags(.timingBudget), .runsTimingBudget) func terminateIsNonBlockingAndFiresOnExitOnce() async throws {
        let environment = try await PTYTestEnvironment()
        defer { environment.removeDirectory() }
        let recorder = PseudoTerminalRecorder()
        let request = try environment.request(environment.executable("sleep"), arguments: ["sleep", "100"])
        let terminal = try await recorder.start(request)
        let watch = try PTYDescriptorWatch()
        try watch.watchAll(of: terminal)

        let clock = ContinuousClock()
        let elapsed = clock.measure { terminal.terminate() }
        #expect(elapsed < PTYTestTiming.nonBlockingCallBound)
        terminal.terminate()

        let exited = try await recorder.waitForExit()
        #expect(exited)
        #expect(recorder.exits == [.signaled(SIGTERM)])
        #expect(PseudoTerminalRecorder.isReaped(terminal.pid))
        let released = try await recorder.waitUntil { terminal.reader.hasEnded && watch.openDescriptors().isEmpty }
        #expect(released, "still open: \(watch.openDescriptors())")
        terminal.terminate()
        try await Task.sleep(for: PTYTestTiming.settleInterval)
        #expect(recorder.exits.count == 1)
    }

    @Test func terminateKillsAShellThatIgnoresTermAndHangUp() async throws {
        let environment = try await PTYTestEnvironment()
        defer { environment.removeDirectory() }
        let recorder = PseudoTerminalRecorder()
        let script = "trap '' TERM HUP; echo IGNORING_$((6*7)); while :; do :; done"
        let reaper = ChildProcessReaper(gracePeriod: PTYTestTiming.shortGracePeriod)
        let terminal = try await recorder.start(environment.shellCommand(script), reaper: reaper)
        let ignoring = try await recorder.waitForOutput("IGNORING_42")
        try #require(ignoring, "output: \(recorder.output)")

        terminal.terminate()
        let exited = try await recorder.waitForExit()
        #expect(exited)
        #expect(recorder.exits == [.signaled(SIGKILL)])
        #expect(PseudoTerminalRecorder.isReaped(terminal.pid))
    }

    @Test func exitRaceTerminateVsNaturalExitReapsOnce() async throws {
        let environment = try await PTYTestEnvironment()
        defer { environment.removeDirectory() }
        let request = try await environment.shellCommand("exit 0")
        var outcomes: [[TerminalExitStatus]] = []
        for iteration in 0 ..< Self.raceIterations {
            let recorder = PseudoTerminalRecorder()
            let terminal = try await recorder.start(request)
            try await Task.sleep(for: PTYTestTiming.raceDelayStep * iteration)
            terminal.terminate()
            let exited = try await recorder.waitForExit()
            #expect(exited)
            let reaped = try await recorder.waitUntil { PseudoTerminalRecorder.isReaped(terminal.pid) }
            #expect(reaped)
            outcomes.append(recorder.exits)
        }
        try await Task.sleep(for: PTYTestTiming.settleInterval)
        #expect(outcomes.allSatisfy { $0.count == 1 }, "onExit calls: \(outcomes)")
        let allowed: [TerminalExitStatus] = [.exited(0), .signaled(SIGTERM), .signaled(SIGHUP)]
        #expect(outcomes.allSatisfy { $0.allSatisfy(allowed.contains) }, "statuses: \(outcomes)")
    }

    @Test func deinitWithoutTerminateKillsAndReaps() async throws {
        let environment = try await PTYTestEnvironment()
        defer { environment.removeDirectory() }
        let recorder = PseudoTerminalRecorder()
        let request = try environment.request(environment.executable("sleep"), arguments: ["sleep", "100"])
        let watch = try PTYDescriptorWatch()
        let (pid, reader) = try await Self.startAndRelease(request, recorder: recorder, watch: watch)

        let reaped = try await recorder.waitUntil { PseudoTerminalRecorder.isReaped(pid) }
        #expect(reaped)
        let released = try await recorder.waitUntil { reader.hasEnded && watch.openDescriptors().isEmpty }
        #expect(released, "still open: \(watch.openDescriptors())")
        try await Task.sleep(for: PTYTestTiming.settleInterval)
        #expect(recorder.exits.isEmpty)
    }

    /// Starts `request`, watches its descriptors, and returns without keeping the terminal: it is released (and its
    /// `deinit` runs) when this function returns. The reader is returned to check that its thread ended.
    private static func startAndRelease(
        _ request: PTYSpawnRequest,
        recorder: PseudoTerminalRecorder,
        watch: PTYDescriptorWatch
    ) async throws -> (pid: pid_t, reader: PTYReader) {
        let terminal = try await recorder.start(request)
        try watch.watchAll(of: terminal)
        return (terminal.pid, terminal.reader)
    }
}
