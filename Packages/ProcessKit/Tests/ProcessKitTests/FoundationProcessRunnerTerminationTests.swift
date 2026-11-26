import CoreKit
import Foundation
import ProcessKit
import Testing

/// Timeout and cancellation stop the child: SIGTERM first, SIGKILL after the grace period if it is still running.
/// The time limits run on a `ManualProcessTimer`, so the tests decide when time passes and never measure it.
/// `.timeLimit` is a hang guard only (nothing waits on it): a broken runner fails the suite instead of hanging it.
@Suite(.timeLimit(.minutes(1)))
struct FoundationProcessRunnerTerminationTests {
    private static let timeout: Duration = .seconds(1)
    private static let shortGrace: Duration = .milliseconds(500)
    private static let longGrace: Duration = .seconds(10)

    @Test func timeoutTerminatesChildAndThrowsTimedOut() async throws {
        let harness = try #require(ShellScriptHarness())
        let directory = try TemporaryDirectory()
        defer { directory.remove() }
        let pidFile = directory.url.appendingPathComponent("pid")
        let timer = ManualProcessTimer()
        let runner = harness.runner(gracePeriod: Self.longGrace, timer: timer)
        let run = ScriptRun {
            try await harness.run(
                "echo $$ > \"$1\"; exec sleep 60", argument: pidFile.path, runner: runner, timeout: Self.timeout
            )
        }
        let pid = try #require(try await run.waitForPID(in: pidFile))
        await timer.waitForRequest(1) // The exit wait, bounded by the timeout.
        #expect(timer.requests[0].duration <= Self.timeout)
        #expect(!run.isFinished)
        #expect(!ShellScriptHarness.isGone(pid))
        timer.fire(0) // The timeout passes.
        #expect(await run.error == .timedOut(executable: harness.shell, timeout: Self.timeout))
        // SIGTERM was enough: the run ended with only the timeout fired, so the grace period was never waited out.
        // The child may exit before the grace wait starts (no grace request at all) or during it (a request the exit
        // cancels, which the detached timer task may record only after the run threw); either way it never fires.
        #expect(timer.requests[0].outcome == .fired)
        let graceRequests = timer.requests.dropFirst()
        #expect(graceRequests.count <= 1)
        #expect(graceRequests.allSatisfy { $0.duration == Self.longGrace && $0.outcome != .fired })
        #expect(ShellScriptHarness.isGone(pid))
    }

    @Test func childIgnoringSigtermIsKilledAfterGracePeriod() async throws {
        let harness = try #require(ShellScriptHarness())
        let directory = try TemporaryDirectory()
        defer { directory.remove() }
        let pidFile = directory.url.appendingPathComponent("pid")
        let timer = ManualProcessTimer()
        let runner = harness.runner(gracePeriod: Self.shortGrace, timer: timer)
        let run = ScriptRun {
            try await harness.run(
                "trap '' TERM; echo $$ > \"$1\"; while :; do sleep 1; done", argument: pidFile.path,
                runner: runner, timeout: Self.timeout
            )
        }
        let pid = try #require(try await run.waitForPID(in: pidFile))
        await timer.waitForRequest(1)
        timer.fire(0) // The timeout passes: SIGTERM, which the child ignores.
        await timer.waitForRequest(2)
        #expect(timer.requests[1].duration == Self.shortGrace)
        #expect(!run.isFinished, "the runner waits out the grace period")
        #expect(!ShellScriptHarness.isGone(pid))
        timer.fire(1) // The grace period passes: SIGKILL.
        #expect(await run.error == .timedOut(executable: harness.shell, timeout: Self.timeout))
        #expect(ShellScriptHarness.isGone(pid))
    }

    @Test func cancellingTaskTerminatesChildAndThrowsCancelled() async throws {
        let harness = try #require(ShellScriptHarness())
        let directory = try TemporaryDirectory()
        defer { directory.remove() }
        let pidFile = directory.url.appendingPathComponent("pid")
        let timer = ManualProcessTimer()
        let runner = harness.runner(timer: timer)
        let run = ScriptRun {
            try await harness.run(
                "echo $$ > \"$1\"; exec sleep 60", argument: pidFile.path, runner: runner, timeout: .seconds(60)
            )
        }
        let pid = try #require(try await run.waitForPID(in: pidFile))
        #expect(!ShellScriptHarness.isGone(pid))
        run.cancel()
        #expect(await run.error == .cancelled(executable: harness.shell))
        #expect(ShellScriptHarness.isGone(pid))
        #expect(!timer.requests.contains { $0.outcome == .fired }, "no time limit ended the run")
    }

    @Test func alreadyCancelledTaskThrowsCancelledWithoutWaiting() async throws {
        let harness = try #require(ShellScriptHarness())
        let task = Task {
            withUnsafeCurrentTask { $0?.cancel() }
            return try await harness.run("exec sleep 60", timeout: .seconds(60))
        }
        let outcome = await task.result
        guard case let .failure(error) = outcome else {
            Issue.record("Expected cancellation error, got \(outcome)")
            return
        }
        #expect(error as? ProcessError == .cancelled(executable: harness.shell))
    }
}
