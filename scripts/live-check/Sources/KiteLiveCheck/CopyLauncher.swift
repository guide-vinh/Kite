import AppKit
import LiveCheckCore

/// Launches the copy by its path with NSWorkspace (`createsNewApplicationInstance`), never by name, records its PID
/// in the PID file, and verifies the PID with `ProcessConflictCheck`. Used only by `run`.
@MainActor
struct CopyLauncher {
    let paths: AgentPaths
    let tools: ToolBox
    let console: Console

    func launch(appearance: Appearance, extraArguments: [String] = []) async throws -> pid_t {
        guard PlistReader.bundleID(at: paths.copyInfoPlist) == paths.identity.bundleID else {
            throw HarnessError.safetyRefusal("\(paths.copyApp.path) is not the prepared copy")
        }
        let configuration = NSWorkspace.OpenConfiguration()
        configuration.createsNewApplicationInstance = true
        configuration.activates = true
        configuration.addsToRecentItems = false
        configuration.arguments = appearance.launchArguments + extraArguments
        let app: NSRunningApplication
        do {
            app = try await NSWorkspace.shared.openApplication(at: paths.copyApp, configuration: configuration)
        } catch {
            throw HarnessError.launchFailed(error.localizedDescription)
        }
        let pid = app.processIdentifier
        try Data("\(pid)\n".utf8).write(to: paths.pidFile, options: .atomic)
        console.line("launched \(paths.identity.executableName) pid \(pid) (\(appearance.rawValue))")
        guard try await Waiter.until(timeout: Timing.launchTimeout, { app.isFinishedLaunching }) else {
            throw HarnessError.launchFailed("pid \(pid) did not finish launching")
        }
        try await ProcessSnapshotReader(tools: tools).requireNoConflicts(paths: paths, expectedPID: pid)
        _ = try await Waiter.until(timeout: Timing.windowTimeout) { !WindowLocator.windows(pid: pid).isEmpty }
        return pid
    }
}
