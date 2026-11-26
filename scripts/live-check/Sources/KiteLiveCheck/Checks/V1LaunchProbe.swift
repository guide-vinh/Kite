import AppKit
import Foundation
import LiveCheckCore

/// One measured relaunch of the copy (V1.perf): quit normally, then from the launch request to the first window in
/// the new PID's AX tree, polled every `Timing.launchPollInterval`; the new PID is read from the launcher's PID file
/// or the running copies with the copy's bundle id. Also the copy's own number (`LaunchTimer`, process start → first
/// window's content) from `log show`. A relaunch right after a quit is warm (files cached): a cold start after a
/// reboot cannot be scripted here.
@MainActor
struct V1LaunchProbe {
    struct Result {
        let toFirstWindow: Duration?
        let appLogged: Int?
    }

    let workspace: V1Workspace

    var context: CheckContext {
        workspace.context
    }

    func measure() async throws -> Result {
        try await workspace.quitCleanly()
        let oldPID = context.pid
        let start = ContinuousClock.now
        let watcher = Task { @MainActor in try await firstWindow(after: start, excluding: oldPID) }
        do {
            try await context.relaunch()
        } catch {
            watcher.cancel()
            throw error
        }
        let measured = try await watcher.value
        return try await Result(toFirstWindow: measured, appLogged: loggedLaunch(since: start))
    }

    private func firstWindow(after start: ContinuousClock.Instant, excluding oldPID: pid_t) async throws -> Duration? {
        let deadline = start.advanced(by: Timing.launchTimeout)
        while ContinuousClock.now < deadline {
            if let pid = newPID(excluding: oldPID), !AXElement.application(pid: pid).windows.isEmpty {
                return ContinuousClock.now - start
            }
            try await Task.sleep(for: Timing.launchPollInterval)
        }
        return nil
    }

    private func newPID(excluding oldPID: pid_t) -> pid_t? {
        // try?: no PID file yet means the launch request has not returned; the running-app list is checked too.
        if let text = try? String(contentsOf: context.paths.pidFile, encoding: .utf8),
           let pid = pid_t(text.trimmingCharacters(in: .whitespacesAndNewlines)), pid != oldPID
        {
            return pid
        }
        return NSRunningApplication.runningApplications(withBundleIdentifier: context.identity.bundleID)
            .first { $0.processIdentifier != oldPID && !$0.isTerminated }?.processIdentifier
    }

    /// The "Launch: first window after <ms> ms" line of this launch (the log read back only to `start`, so an
    /// earlier launch's line cannot count), if the log kept it.
    private func loggedLaunch(since start: ContinuousClock.Instant) async throws -> Int? {
        _ = try await Waiter.until { try await readLog(since: start) != nil }
        return try await readLog(since: start)
    }

    private func readLog(since start: ContinuousClock.Instant) async throws -> Int? {
        let elapsed = ContinuousClock.now - start
        let seconds = min(Int(elapsed.components.seconds) + 1, Timing.launchLogLookbackSeconds)
        let arguments = V1LaunchLog.arguments(subsystem: context.identity.bundleID, lastSeconds: seconds)
        let result = try await context.tools.shell.run(context.tools.tool("log"), arguments)
        return V1LaunchLog.milliseconds(in: result.output).last
    }
}
