import AppKit
import ApplicationServices
import LiveCheckCore

/// `explore`: for check authors, no input and no activation. Lock → prepare → fixtures → stale state cleaned →
/// `--default`s written into the copy's domain → frontmost recorded → hidden, non-activating launch (opening the
/// `--open` fixtures) → focus check after `Timing.exploreFocusSettle` and again before the dump → dump → quit by PID
/// and full cleanup, always (also on SIGINT/SIGTERM) → lock removed. If the copy took focus it is quit at once (exit
/// 2).
@MainActor
struct ExploreCommand {
    let command: ParsedCommand
    let paths: AgentPaths
    let tools: ToolBox
    let console: Console

    func execute(app source: URL) async -> RunExitStatus {
        guard command.opens.isEmpty else {
            console.error("explore: --open is refused (Lead, LC1): opening a folder unhides the copy's window on the "
                + "user's screen; seed the copy's restore state with --default instead; nothing launched")
            return .setupError
        }
        guard AXIsProcessTrusted() else {
            console.error("explore: Accessibility permission missing for the calling process; nothing launched")
            return .setupError
        }
        guard !FileManager.default.fileExists(atPath: paths.pidFile.path) else {
            console.error("explore: \(paths.pidFile.path) exists (a run may be using the copy); nothing launched")
            return .setupError
        }
        let lock = ExploreLock(paths: paths)
        do {
            try lock.take(owner: command.owner ?? "")
        } catch {
            console.error("explore: \(error.localizedDescription)")
            return .setupError
        }
        let task = Task { @MainActor in try await explore(source: source) }
        let trap = SignalTrap { number in
            console.error("signal \(number): stopping explore, then cleaning up")
            task.cancel()
        }
        let status = await outcome(of: task)
        let cleaned = await cleanUp()
        trap.cancel()
        releaseLock(lock)
        return cleaned || status != .success ? status : .aborted
    }

    private func outcome(of task: Task<URL, any Error>) async -> RunExitStatus {
        do {
            let out = try await task.value
            console.line("explore: dump written to \(out.path)")
            return .success
        } catch is CancellationError {
            console.error("explore: cancelled")
            return .aborted
        } catch let error as HarnessError where error.isAbort {
            console.error("explore: \(error.localizedDescription)")
            return .aborted
        } catch {
            console.error("explore: \(error.localizedDescription)")
            return .setupError
        }
    }

    private func explore(source: URL) async throws -> URL {
        try await CopyPreparer(paths: paths, tools: tools, console: console).prepare(source: source)
        try await FixtureBuilder(paths: paths, tools: tools, console: console).build()
        try await CopyCleaner(paths: paths, tools: tools, console: console).cleanStaleState()
        try await writeDefaults()
        let urls = command.opens.map { paths.fixtures.appendingPathComponent($0) }
        let before = FrontmostAppReader(identity: paths.identity).frontmostBundleID
        console.step("explore: launch hidden, not activating (frontmost now: \(before ?? "none"))")
        let options = LaunchOptions(appearance: .light, urls: urls, activates: false, hides: true)
        let pid = try await CopyLauncher(paths: paths, tools: tools, console: console).launch(options)
        try await Waiter.pause(Timing.exploreFocusSettle)
        try await requireFocusUntouched(pid: pid, before: before)
        let appeared = try await Waiter.until(timeout: Timing.windowTimeout) {
            !AXElement.application(pid: pid).windows.isEmpty || !WindowLocator.allWindows(pid: pid).isEmpty
        }
        let restored = try await awaitRestoredWindows(pid: pid)
        try await requireFocusUntouched(pid: pid, before: before)
        let header = [
            "app: \(source.path)", "copy: \(paths.identity.bundleID) pid \(pid)",
            "opened: \(command.opens.isEmpty ? "-" : command.opens.joined(separator: ", "))",
            "defaults: \(command.defaults.isEmpty ? "-" : command.defaults.map(\.key).joined(separator: ", "))",
            "frontmost (unchanged): \(before ?? "none")", "windows appeared: \(appeared)",
            "restored project windows: \(restored.map(String.init) ?? "not seeded")",
        ]
        let out = outURL()
        try Data(ExploreDump(pid: pid).text(header: header).utf8).write(to: out, options: .atomic)
        return out
    }

    /// With `projects.windows` seeded: waits (bounded) for a window that is not the Welcome window, then lets the
    /// trees fill. Returns how many such windows showed, `nil` when nothing was seeded.
    private func awaitRestoredWindows(pid: pid_t) async throws -> Int? {
        guard command.defaults.contains(where: { $0.key == V1Labels.projectWindowsKey }) else { return nil }
        let projectWindows = {
            AXElement.application(pid: pid).windows.filter { $0.identifier != V1Labels.welcomeIdentifier }.count
        }
        let shown = try await Waiter.until(timeout: Timing.exploreRestoreWait) { projectWindows() > 0 }
        console.line("explore: restored project windows \(shown ? "appeared" : "did not appear in time")")
        try await Waiter.pause(Timing.exploreTreeSettle)
        return projectWindows()
    }

    private func writeDefaults() async throws {
        let domain = paths.identity.bundleID
        try CleanupPathPolicy(identity: paths.identity).validate(domain)
        let defaults = try tools.tool("defaults")
        for entry in command.defaults {
            _ = try await tools.shell.checked(defaults, entry.writeArguments(domain: domain))
            console.line("defaults write \(domain) \(entry.key) \(entry.value.arguments.joined(separator: " "))")
        }
    }

    /// Fresh `NSRunningApplication` lookup each time (cached properties may lag a run-loop turn).
    private func requireFocusUntouched(pid: pid_t, before: String?) async throws {
        let copy = NSRunningApplication(processIdentifier: pid)
        let problem = ExploreFocusCheck.problem(
            frontmostBefore: before,
            frontmostNow: FrontmostAppReader(identity: paths.identity).frontmostBundleID,
            copyIsActive: copy?.isActive ?? false,
            copyIsHidden: copy?.isHidden ?? true,
            copyOnScreenWindows: WindowLocator.windows(pid: pid).count,
            copyBundleID: paths.identity.bundleID
        )
        guard let problem else {
            console.line("explore: focus untouched, the copy is hidden and not active")
            return
        }
        console.error("explore: \(problem); quitting the copy now")
        _ = try await CopyTerminator(identity: paths.identity, console: console, label: "explore").forceQuit(pid: pid)
        throw HarnessError.exploreTookFocus(problem)
    }

    private func outURL() -> URL {
        if let out = command.out {
            return URL(fileURLWithPath: out).standardizedFileURL
        }
        let name = EvidenceNaming.exploreFileName(for: Date(), timeZone: .current)
        return paths.agentFolder.appendingPathComponent(name, isDirectory: false)
    }

    /// The launched copy (PID file) is force-quit first (see `CopyTerminator.forceQuit`), then the full cleanup.
    private func cleanUp() async -> Bool {
        do {
            // try?: no PID file means explore never launched the copy.
            if let text = try? String(contentsOf: paths.pidFile, encoding: .utf8),
               let pid = pid_t(text.trimmingCharacters(in: .whitespacesAndNewlines))
            {
                let terminator = CopyTerminator(identity: paths.identity, console: console, label: "explore")
                guard try await terminator.forceQuit(pid: pid) else {
                    throw HarnessError.quitFailed("pid \(pid) is still running")
                }
            }
            try await CopyCleaner(paths: paths, tools: tools, console: console).clean()
            return true
        } catch {
            console.error("cleanup: \(error.localizedDescription)")
            return false
        }
    }

    private func releaseLock(_ lock: ExploreLock) {
        do {
            try lock.release()
            console.line("explore: lock removed")
        } catch {
            console.error("explore: lock not removed: \(error.localizedDescription)")
        }
    }
}
