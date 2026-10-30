/// What `FoundationProcessRunner` waits on for its time limits: the run's timeout (exit, then output drain) and the
/// grace period between SIGTERM and SIGKILL. Production uses `ContinuousProcessTimer` (real time); tests inject a
/// timer they fire themselves, so a timeout test does not depend on how fast the machine is.
public protocol ProcessTimer: Sendable {
    /// Returns once `duration` has passed. Throws `CancellationError` when the calling task is cancelled first
    /// (as `Task.sleep` does); the runner cancels the wait as soon as the process exits.
    func sleep(for duration: Duration) async throws
}
