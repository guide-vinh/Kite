import CoreKit
import Foundation
import ProcessKit
import Testing

struct FoundationProcessRunnerTerminationTests {
    private static let timeout: Duration = .seconds(1)
    private static let shortGrace: Duration = .milliseconds(500)
    private static let longGrace: Duration = .seconds(10)
    /// Generous upper bound for "returned promptly" checks on a loaded machine.
    private static let slack: Duration = .seconds(4)

    @Test func timeoutTerminatesChildAndThrowsTimedOut() async throws {
        let harness = try #require(ShellScriptHarness())
        let directory = try TemporaryDirectory()
        defer { directory.remove() }
        let pidFile = directory.url.appendingPathComponent("pid")
        let clock = ContinuousClock()
        let start = clock.now
        let error = await #expect(throws: ProcessError.self) {
            try await harness.run(
                "echo $$ > \"$1\"; exec sleep 60", argument: pidFile.path,
                runner: harness.runner(gracePeriod: Self.longGrace), timeout: Self.timeout
            )
        }
        let elapsed = clock.now - start
        #expect(error == .timedOut(executable: harness.shell, timeout: Self.timeout))
        // SIGTERM is enough here, so the long grace period must not be waited out.
        #expect(elapsed >= Self.timeout)
        #expect(elapsed < Self.timeout + Self.slack)
        let pid = try #require(try await ShellScriptHarness.waitForPID(in: pidFile))
        #expect(ShellScriptHarness.isGone(pid))
    }

    @Test func childIgnoringSigtermIsKilledAfterGracePeriod() async throws {
        let harness = try #require(ShellScriptHarness())
        let directory = try TemporaryDirectory()
        defer { directory.remove() }
        let pidFile = directory.url.appendingPathComponent("pid")
        let clock = ContinuousClock()
        let start = clock.now
        let error = await #expect(throws: ProcessError.self) {
            try await harness.run(
                "trap '' TERM; echo $$ > \"$1\"; while :; do sleep 1; done", argument: pidFile.path,
                runner: harness.runner(gracePeriod: Self.shortGrace), timeout: Self.timeout
            )
        }
        let elapsed = clock.now - start
        #expect(error == .timedOut(executable: harness.shell, timeout: Self.timeout))
        #expect(elapsed >= Self.timeout + Self.shortGrace)
        #expect(elapsed < Self.timeout + Self.shortGrace + Self.slack)
        let pid = try #require(try await ShellScriptHarness.waitForPID(in: pidFile))
        #expect(ShellScriptHarness.isGone(pid))
    }

    @Test func cancellingTaskTerminatesChildAndThrowsCancelled() async throws {
        let harness = try #require(ShellScriptHarness())
        let directory = try TemporaryDirectory()
        defer { directory.remove() }
        let pidFile = directory.url.appendingPathComponent("pid")
        let task = Task {
            try await harness.run("echo $$ > \"$1\"; exec sleep 60", argument: pidFile.path, timeout: .seconds(60))
        }
        let pid = try #require(try await ShellScriptHarness.waitForPID(in: pidFile))
        #expect(!ShellScriptHarness.isGone(pid))
        task.cancel()
        let outcome = await task.result
        guard case let .failure(error) = outcome else {
            Issue.record("Expected cancellation error, got \(outcome)")
            return
        }
        #expect(error as? ProcessError == .cancelled(executable: harness.shell))
        #expect(ShellScriptHarness.isGone(pid))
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
