import CoreKit
import Darwin
import Foundation
import ProcessKit
import Testing

/// The child exits at once but a background grandchild keeps stdout open: timeout and cancellation
/// must still bound the call.
struct FoundationProcessRunnerDrainTests {
    private static let timeout: Duration = .seconds(1)
    /// Generous upper bound for "returned promptly" checks on a loaded machine.
    private static let slack: Duration = .seconds(4)
    /// The `sleep` grandchild holds stdout far longer than the test may take.
    /// Writes the grandchild PID to `$1` and the shell's own PID to `$1.sh`.
    private static let script = "sleep 60 & echo $! > \"$1\"; echo $$ > \"$1.sh\"; printf hi"

    @Test func grandchildHoldingPipeThrowsTimedOutWithinTimeout() async throws {
        let harness = try #require(ShellScriptHarness())
        let directory = try TemporaryDirectory()
        defer { directory.remove() }
        let pidFile = directory.url.appendingPathComponent("pid")
        let clock = ContinuousClock()
        let start = clock.now
        let error = await #expect(throws: ProcessError.self) {
            try await harness.run(Self.script, argument: pidFile.path, timeout: Self.timeout)
        }
        let elapsed = clock.now - start
        let grandchild = try #require(try await ShellScriptHarness.waitForPID(in: pidFile))
        defer { kill(grandchild, SIGKILL) }
        #expect(error == .timedOut(executable: harness.shell, timeout: Self.timeout))
        #expect(elapsed >= Self.timeout)
        #expect(elapsed < Self.timeout + Self.slack)
        // The grandchild is still alive, so the timeout really came from the drain wait.
        #expect(!ShellScriptHarness.isGone(grandchild))
    }

    @Test func grandchildHoldingPipeCancellationThrowsCancelledPromptly() async throws {
        let harness = try #require(ShellScriptHarness())
        let directory = try TemporaryDirectory()
        defer { directory.remove() }
        let pidFile = directory.url.appendingPathComponent("pid")
        let task = Task {
            try await harness.run(Self.script, argument: pidFile.path, timeout: .seconds(60))
        }
        let grandchild = try #require(try await ShellScriptHarness.waitForPID(in: pidFile))
        defer { kill(grandchild, SIGKILL) }
        let shellPID = try #require(try await ShellScriptHarness.waitForPID(in: pidFile.appendingPathExtension("sh")))
        // Cancel only once the shell itself has exited and been reaped, so the drain wait is what gets cancelled.
        #expect(try await Self.waitUntilGone(shellPID))
        let clock = ContinuousClock()
        let start = clock.now
        task.cancel()
        let outcome = await task.result
        let elapsed = clock.now - start
        guard case let .failure(error) = outcome else {
            Issue.record("Expected cancellation error, got \(outcome)")
            return
        }
        #expect(error as? ProcessError == .cancelled(executable: harness.shell))
        #expect(elapsed < Self.slack)
        #expect(!ShellScriptHarness.isGone(grandchild))
    }

    private static func waitUntilGone(_ pid: pid_t) async throws -> Bool {
        let clock = ContinuousClock()
        let deadline = clock.now.advanced(by: ShellScriptHarness.pollLimit)
        while clock.now < deadline {
            if ShellScriptHarness.isGone(pid) {
                return true
            }
            try await Task.sleep(for: ShellScriptHarness.pollInterval)
        }
        return false
    }
}
