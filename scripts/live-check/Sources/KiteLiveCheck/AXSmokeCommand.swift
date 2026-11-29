import AppKit
import ApplicationServices
import LiveCheckCore

/// `ax-smoke` (LC8): background-only proof that the checks see a project window's content. No input, no activation.
/// Refuses while the screen is locked (macOS then answers every window read of another app with the application
/// element itself, LC8). Lock (`explore.lock`) → prepare → fixtures → per launch: stale state cleaned, frontmost
/// recorded, the copy launched without activating it on `AXSmokeTally.fixture` (its window shows, as in a run; the
/// launch asks for the full Accessibility tree, `AccessibilityEnhancer`), the rail awaited through the project's
/// `projectSlot.host` (`AXSlotProbe`), focus checked, the copy quit by its PID → full cleanup, always (also on
/// SIGINT/SIGTERM) → lock removed. Exit 0 only when every launch saw the rail; a focus change quits the copy (exit 2).
@MainActor
struct AXSmokeCommand {
    let command: ParsedCommand
    let paths: AgentPaths
    let tools: ToolBox
    let console: Console

    func execute(app source: URL) async -> RunExitStatus {
        if let refusal = preflightRefusal() {
            console.error("ax-smoke: \(refusal); nothing launched")
            return .setupError
        }
        let lock = ExploreLock(paths: paths)
        do {
            try lock.take(owner: command.owner ?? "")
        } catch {
            console.error("ax-smoke: \(error.localizedDescription)")
            return .setupError
        }
        let task = Task { @MainActor in try await smoke(source: source) }
        let trap = SignalTrap { number in
            console.error("signal \(number): stopping ax-smoke, then cleaning up")
            task.cancel()
        }
        let status = await outcome(of: task)
        let cleaned = await cleanUp()
        trap.cancel()
        releaseLock(lock)
        return cleaned || status != .success ? status : .aborted
    }

    private func preflightRefusal() -> String? {
        guard AXIsProcessTrusted() else { return "Accessibility permission missing for the calling process" }
        let session = SessionReader.current()
        guard session.isUsable else { return "\(SessionLockState.lockedReason) (\(session.summary))" }
        guard !FileManager.default.fileExists(atPath: paths.pidFile.path) else {
            return "\(paths.pidFile.path) exists (a run may be using the copy)"
        }
        return nil
    }

    private func outcome(of task: Task<AXSmokeTally, any Error>) async -> RunExitStatus {
        do {
            let tally = try await task.value
            console.line(tally.summary)
            return tally.exitStatus
        } catch is CancellationError {
            console.error("ax-smoke: cancelled")
            return .aborted
        } catch let error as HarnessError where error.isAbort {
            console.error("ax-smoke: \(error.localizedDescription)")
            return .aborted
        } catch {
            console.error("ax-smoke: \(error.localizedDescription)")
            return .setupError
        }
    }

    private func smoke(source: URL) async throws -> AXSmokeTally {
        try await CopyPreparer(paths: paths, tools: tools, console: console).prepare(source: source)
        try await FixtureBuilder(paths: paths, tools: tools, console: console).build()
        var launches: [AXSmokeLaunch] = []
        for index in 1 ... command.launches {
            try await CopyCleaner(paths: paths, tools: tools, console: console).cleanStaleState()
            let launch = try await oneLaunch(index)
            console.line(launch.line)
            launches.append(launch)
        }
        return AXSmokeTally(launches: launches)
    }

    private func oneLaunch(_ index: Int) async throws -> AXSmokeLaunch {
        let before = FrontmostAppReader(identity: paths.identity).frontmostBundleID
        let frontmost = before ?? "none"
        console.step("ax-smoke: launch \(index) of \(command.launches), not activating (frontmost: \(frontmost))")
        let fixture = paths.fixtures.appendingPathComponent(AXSmokeTally.fixture, isDirectory: true)
        let options = LaunchOptions(appearance: .light, urls: [fixture], activates: false, hides: false)
        let pid = try await CopyLauncher(paths: paths, tools: tools, console: console).launch(options)
        let enhanced = AXElement.application(pid: pid).bool(EnhancedUIReading.attribute) == true
        let clock = ContinuousClock()
        let start = clock.now
        let probe = AXSlotProbe(pid: pid, title: AXSmokeTally.fixture)
        var reading = AXSlotProbe.Reading()
        _ = try await Waiter.until(timeout: Timing.axSmokeRailWait) {
            reading = probe.read()
            return reading.railSeen
        }
        let elapsed = clock.now - start
        try await requireFocusUntouched(pid: pid, before: before)
        try await quit(pid: pid)
        return AXSmokeLaunch(
            index: index, pid: pid, enhancedUIOn: enhanced, windowSeen: reading.windowSeen,
            hostSeen: reading.hostSeen, hostChildrenCode: reading.hostChildrenCode,
            hostChildren: reading.hostChildren, railSeen: reading.railSeen,
            elapsedMilliseconds: Int(V1LatencyStats.milliseconds(elapsed))
        )
    }

    /// Fresh `NSRunningApplication` lookup each time (cached properties may lag a run-loop turn).
    private func requireFocusUntouched(pid: pid_t, before: String?) async throws {
        let problem = ExploreFocusCheck.focusProblem(
            frontmostBefore: before,
            frontmostNow: FrontmostAppReader(identity: paths.identity).frontmostBundleID,
            copyIsActive: NSRunningApplication(processIdentifier: pid)?.isActive ?? false,
            copyBundleID: paths.identity.bundleID
        )
        guard let problem else { return }
        console.error("ax-smoke: \(problem); quitting the copy now")
        _ = try await CopyTerminator(identity: paths.identity, console: console, label: "ax-smoke").forceQuit(pid: pid)
        throw HarnessError.exploreTookFocus(problem)
    }

    /// Force-quit, as `explore` does: a normal quit may ask Terminate / Cancel (the terminal's shell is running), and
    /// that question activates the copy.
    private func quit(pid: pid_t) async throws {
        let terminator = CopyTerminator(identity: paths.identity, console: console, label: "ax-smoke")
        guard try await terminator.forceQuit(pid: pid) else {
            throw HarnessError.quitFailed("pid \(pid) is still running")
        }
        try FileManager.default.removeItem(at: paths.pidFile)
    }

    /// A launched copy still in the PID file is force-quit first (see `CopyTerminator.forceQuit`), then the full
    /// cleanup.
    private func cleanUp() async -> Bool {
        do {
            // try?: no PID file means the last launch was quit already (or none happened).
            if let text = try? String(contentsOf: paths.pidFile, encoding: .utf8),
               let pid = pid_t(text.trimmingCharacters(in: .whitespacesAndNewlines))
            {
                let terminator = CopyTerminator(identity: paths.identity, console: console, label: "ax-smoke")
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
            console.line("ax-smoke: lock removed")
        } catch {
            console.error("ax-smoke: lock not removed: \(error.localizedDescription)")
        }
    }
}
