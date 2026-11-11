import AppKit
import LiveCheckCore

/// Quits the copy by a verified PID: `terminate()`, a bounded wait, then `forceTerminate()` for that same PID only.
/// Refuses any PID whose bundle id is not the copy's.
@MainActor
struct CopyTerminator {
    let identity: CopyIdentity
    let console: Console

    /// Returns `true` when the PID is gone afterwards.
    func quit(pid: pid_t) async throws -> Bool {
        guard let app = NSRunningApplication(processIdentifier: pid) else {
            console.line("cleanup: pid \(pid) is not running")
            return true
        }
        guard identity.isCopy(bundleID: app.bundleIdentifier) else {
            throw HarnessError.safetyRefusal(
                "pid \(pid) has bundle id \(app.bundleIdentifier ?? "none"), not \(identity.bundleID); not quitting it"
            )
        }
        console.line("cleanup: terminate pid \(pid)")
        app.terminate()
        if try await Waiter.until(timeout: Timing.terminateWait, { app.isTerminated }) {
            return true
        }
        guard NSRunningApplication(processIdentifier: pid)?.bundleIdentifier == identity.bundleID else {
            return app.isTerminated
        }
        console.line("cleanup: forceTerminate pid \(pid)")
        app.forceTerminate()
        return try await Waiter.until(timeout: Timing.forceTerminateWait) { app.isTerminated }
    }
}
