import CoreKit
import Darwin
import Foundation
import ProcessKit
import Testing

/// The child exits but a background grandchild keeps stdout open: timeout and cancellation must still bound the call.
/// The time limits run on a `ManualProcessTimer`: the tests decide when time passes and never measure it.
/// `.timeLimit` is a hang guard only (nothing waits on it): a broken runner fails the suite instead of hanging it.
@Suite(.timeLimit(.minutes(1)))
struct FoundationProcessRunnerDrainTests {
    private static let timeout: Duration = .seconds(1)
    /// The `sleep` grandchild holds stdout far longer than the test may take. Writes the grandchild PID to `$1`, then
    /// waits for the test to create `$1.go` before the shell itself exits (so its exit comes after the runner's exit
    /// wait has started), and exits printing "hi".
    private static let script =
        "sleep 60 & echo $! > \"$1\"; while [ ! -e \"$1.go\" ]; do sleep 0.01; done; printf hi"

    /// Starts the script and lets the shell exit once the exit wait (timer request 0) is pending; returns when the
    /// output drain wait (request 1) is pending, with the grandchild's PID.
    private func startDraining(
        harness: ShellScriptHarness, timer: ManualProcessTimer, pidFile: URL, timeout: Duration
    ) async throws -> (ScriptRun, pid_t) {
        let runner = harness.runner(timer: timer)
        let run = ScriptRun {
            try await harness.run(Self.script, argument: pidFile.path, runner: runner, timeout: timeout)
        }
        await timer.waitForRequest(1)
        let grandchild = try #require(try await run.waitForPID(in: pidFile))
        try Data().write(to: pidFile.appendingPathExtension("go"))
        await timer.waitForRequest(2) // The shell exited (request 0 ended) and the drain wait started.
        #expect(timer.requests[0].outcome == .cancelled, "the exit ended the exit wait")
        #expect(timer.requests[1].outcome == .pending)
        return (run, grandchild)
    }

    @Test func grandchildHoldingPipeThrowsTimedOutWithinTimeout() async throws {
        let harness = try #require(ShellScriptHarness())
        let directory = try TemporaryDirectory()
        defer { directory.remove() }
        let pidFile = directory.url.appendingPathComponent("pid")
        let timer = ManualProcessTimer()
        let (run, grandchild) = try await startDraining(
            harness: harness, timer: timer, pidFile: pidFile, timeout: Self.timeout
        )
        defer { kill(grandchild, SIGKILL) }
        #expect(timer.requests[1].duration <= Self.timeout, "the drain only gets the time left")
        #expect(!run.isFinished)
        timer.fire(1) // The rest of the timeout passes while the grandchild holds stdout.
        #expect(await run.error == .timedOut(executable: harness.shell, timeout: Self.timeout))
        // The grandchild is still alive, so the timeout really came from the drain wait.
        #expect(!ShellScriptHarness.isGone(grandchild))
    }

    @Test func grandchildHoldingPipeCancellationThrowsCancelledPromptly() async throws {
        let harness = try #require(ShellScriptHarness())
        let directory = try TemporaryDirectory()
        defer { directory.remove() }
        let pidFile = directory.url.appendingPathComponent("pid")
        let timer = ManualProcessTimer()
        let (run, grandchild) = try await startDraining(
            harness: harness, timer: timer, pidFile: pidFile, timeout: .seconds(60)
        )
        defer { kill(grandchild, SIGKILL) }
        run.cancel() // Cancels the drain wait.
        #expect(await run.error == .cancelled(executable: harness.shell))
        // Promptly: no time limit ended the call, the cancellation did.
        #expect(!timer.requests.contains { $0.outcome == .fired })
        #expect(!ShellScriptHarness.isGone(grandchild))
    }
}
