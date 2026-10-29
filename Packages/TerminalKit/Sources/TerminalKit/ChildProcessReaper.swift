import Darwin
import Dispatch
import os

/// Waits for a child process off the main thread, escalating to SIGKILL after a grace period, and reaps it.
///
/// Needed because SwiftTerm's `LocalProcess.terminate()` cancels its own exit monitor, so nobody else
/// would call `waitpid` and the shell would stay a zombie.
struct ChildProcessReaper: Sendable {
    let gracePeriod: Duration

    /// Returns the raw `waitpid` status, or `nil` if the process could not be waited for (e.g. already reaped).
    func reap(pid: pid_t) async -> Int32? {
        let gracePeriod = gracePeriod
        return await withCheckedContinuation { continuation in
            DispatchQueue.global(qos: .utility).async {
                continuation.resume(returning: Self.blockingReap(pid: pid, gracePeriod: gracePeriod))
            }
        }
    }

    /// Fire-and-forget variant for a session that is being deallocated: nobody awaits the status.
    /// Escalates to SIGKILL after the grace period and reaps the process on a background queue.
    func reapDetached(pid: pid_t) {
        let gracePeriod = gracePeriod
        DispatchQueue.global(qos: .utility).async {
            // The owner is gone, so the status has no consumer; reaping is what matters.
            _ = Self.blockingReap(pid: pid, gracePeriod: gracePeriod)
        }
    }

    /// Runs on a background queue only.
    private static func blockingReap(pid: pid_t, gracePeriod: Duration) -> Int32? {
        // `hasExited` is set while the process is still an un-reaped zombie (WNOWAIT), so the SIGKILL timer
        // can never hit a recycled PID.
        let hasExited = OSAllocatedUnfairLock(initialState: false)
        let killTimer = DispatchSource.makeTimerSource(queue: .global(qos: .utility))
        killTimer.schedule(deadline: .now() + seconds(gracePeriod))
        killTimer.setEventHandler {
            hasExited.withLock { exited in
                if !exited {
                    kill(pid, SIGKILL)
                }
            }
        }
        killTimer.resume()
        waitForExitWithoutReaping(pid: pid)
        hasExited.withLock { $0 = true }
        killTimer.cancel()
        return waitAndReap(pid: pid)
    }

    private static func waitForExitWithoutReaping(pid: pid_t) {
        var info = siginfo_t()
        while waitid(P_PID, id_t(pid), &info, WEXITED | WNOWAIT) == -1, errno == EINTR {}
    }

    private static func waitAndReap(pid: pid_t) -> Int32? {
        var status: Int32 = 0
        var result: pid_t
        repeat {
            result = waitpid(pid, &status, 0)
        } while result == -1 && errno == EINTR
        return result == pid ? status : nil
    }

    private static func seconds(_ duration: Duration) -> Double {
        let (seconds, attoseconds) = duration.components
        return Double(seconds) + Double(attoseconds) / Double(Self.attosecondsPerSecond)
    }

    private static let attosecondsPerSecond: Int64 = 1_000_000_000_000_000_000
}
