import AppKit
import LiveCheckCore

/// Quits the copy by a verified PID: `terminate()` (so the app saves its state), a bounded wait, then
/// `forceTerminate()` for that same PID only, said in the log. Refuses any PID whose bundle id is not the copy's.
@MainActor
struct CopyTerminator {
    let identity: CopyIdentity
    let console: Console
    /// Prefix of the log lines (`cleanup`, or `[R] quit` when a check quits the copy).
    var label = "cleanup"

    /// Returns `true` when the PID is gone afterwards.
    func quit(pid: pid_t) async throws -> Bool {
        guard let app = NSRunningApplication(processIdentifier: pid) else {
            console.line("\(label): pid \(pid) is not running")
            return true
        }
        guard identity.isCopy(bundleID: app.bundleIdentifier) else {
            throw HarnessError.safetyRefusal(
                "pid \(pid) has bundle id \(app.bundleIdentifier ?? "none"), not \(identity.bundleID); not quitting it"
            )
        }
        console.line("\(label): terminate pid \(pid)")
        app.terminate()
        if try await Waiter.until(timeout: Timing.terminateWait, { Self.isGone(pid, app) }) {
            return true
        }
        guard NSRunningApplication(processIdentifier: pid)?.bundleIdentifier == identity.bundleID else {
            return Self.isGone(pid, app)
        }
        console.line("\(label): pid \(pid) did not exit after terminate(); forceTerminate pid \(pid)")
        app.forceTerminate()
        return try await Waiter.until(timeout: Timing.forceTerminateWait) { Self.isGone(pid, app) }
    }

    /// `forceTerminate()` at once, for the verified PID only. For `explore`: a normal quit may ask Terminate / Cancel
    /// (a terminal still starting its shell) and that question activates the app, which explore must never allow.
    func forceQuit(pid: pid_t) async throws -> Bool {
        guard let app = NSRunningApplication(processIdentifier: pid) else {
            console.line("\(label): pid \(pid) is not running")
            return true
        }
        guard identity.isCopy(bundleID: app.bundleIdentifier) else {
            throw HarnessError.safetyRefusal(
                "pid \(pid) has bundle id \(app.bundleIdentifier ?? "none"), not \(identity.bundleID); not quitting it"
            )
        }
        console.line("\(label): forceTerminate pid \(pid) (no quit question can activate it)")
        app.forceTerminate()
        return try await Waiter.until(timeout: Timing.forceTerminateWait) { Self.isGone(pid, app) }
    }

    /// Final cleanup: `quit(pid:)` only while the copy is frontmost (a quit question then takes no focus);
    /// otherwise `forceQuit(pid:)`, since the quit question would call `NSApp.activate()` and take the user's focus.
    func quitForCleanup(pid: pid_t) async throws -> Bool {
        guard let app = NSRunningApplication(processIdentifier: pid), !app.isTerminated else {
            console.line("\(label): pid \(pid) is not running")
            return true
        }
        let front = FrontmostAppReader(identity: identity).frontmostBundleID
        if app.isActive, identity.isCopy(bundleID: front) {
            return try await quit(pid: pid)
        }
        console.line("\(label): the copy is not frontmost (frontmost \(front ?? "none")); no normal quit")
        return try await forceQuit(pid: pid)
    }

    /// A fresh lookup as well as the cached instance: `NSRunningApplication` properties may lag a run-loop turn.
    private static func isGone(_ pid: pid_t, _ app: NSRunningApplication) -> Bool {
        app.isTerminated || NSRunningApplication(processIdentifier: pid)?.isTerminated ?? true
    }
}
