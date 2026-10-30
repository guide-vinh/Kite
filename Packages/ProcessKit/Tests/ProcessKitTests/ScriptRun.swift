import CoreKit
import Foundation
import os

/// One `ShellScriptHarness.run` call in its own task, which also records when it has finished (so waits for the
/// script's side effects end once nothing more can happen, instead of at a wall-clock deadline).
final class ScriptRun: Sendable {
    private let finished: OSAllocatedUnfairLock<Bool>
    private let task: Task<ProcessResult, any Error>

    init(_ body: @escaping @Sendable () async throws -> ProcessResult) {
        let finished = OSAllocatedUnfairLock(initialState: false)
        self.finished = finished
        task = Task {
            defer { finished.withLock { $0 = true } }
            return try await body()
        }
    }

    var isFinished: Bool {
        finished.withLock { $0 }
    }

    func cancel() {
        task.cancel()
    }

    /// The run's outcome; its error is always a `ProcessError`.
    var result: Result<ProcessResult, any Error> {
        get async { await task.result }
    }

    /// The `ProcessError` the run threw, or `nil` when it returned.
    var error: ProcessError? {
        get async {
            guard case let .failure(error) = await task.result else { return nil }
            return error as? ProcessError
        }
    }

    /// Waits until the script has written a PID to `file`; `nil` if the run finished without one. No deadline.
    func waitForPID(in file: URL) async throws -> pid_t? {
        while true {
            let done = isFinished // Read before the file: a run that finished has written all it ever will.
            if let pid = ShellScriptHarness.readPID(in: file) {
                return pid
            }
            if done {
                return nil
            }
            try await Task.sleep(for: ShellScriptHarness.pollInterval)
        }
    }
}
