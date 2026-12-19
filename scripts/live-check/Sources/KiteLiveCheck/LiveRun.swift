import ApplicationServices
import Foundation
import LiveCheckCore

/// `run`: the live run. Refuses without the heavy lock, and with the screen locked or the session off the console
/// (exit 3, nothing launched). During the run `caffeinate -dimsu -w <pid>` holds sleep off (`SleepPreventer`); a lock
/// pauses the run and the current check starts again once unlocked (`CheckResumer`; only a lock past
/// `Timing.lockPauseLimit` makes the remaining checks NOT RUN, exit 2); any internet socket of the copy's process tree
/// stops the run at once (exit 4, `NetworkAssert`).
/// Order: prepare → fixtures → cleanup of stale state → launch the copy by path → conflict check → each selected
/// check (run, screenshot, network sample, result line) → cleanup, always (also after an abort and on
/// SIGINT/SIGTERM, which cancel the checks).
@MainActor
struct LiveRun {
    let command: ParsedCommand
    let paths: AgentPaths
    let tools: ToolBox
    let console: Console
    let catalog: CheckCatalog

    func execute(app source: URL, lockOwner: String) async -> RunExitStatus {
        // try?: an unreadable owner file is the same as no lock, which `LockOwnerCheck` reports as `.noLock`.
        let owner = try? String(contentsOf: paths.heavyLockOwner, encoding: .utf8)
        let lock = LockOwnerCheck.check(ownerFileContents: owner, requestedOwner: lockOwner)
        guard lock == .held else {
            console.error(HarnessError.lockNotHeld("\(lock) at \(paths.heavyLockOwner.path)").localizedDescription)
            return .setupError
        }
        guard AXIsProcessTrusted() else {
            console.error("Accessibility permission missing for the calling process; nothing launched")
            return .setupError
        }
        let session = SessionReader.current()
        guard session.isUsable else {
            console.error("\(SessionLockState.lockedReason) (\(session.summary)); nothing launched")
            return .setupError
        }
        let evidence: EvidenceStore
        do {
            evidence = try EvidenceStore(folder: evidenceFolder())
            try console.attachLog(evidence.logURL)
        } catch {
            console.error("evidence folder: \(error.localizedDescription)")
            return .setupError
        }
        var summary = RunSummary()
        let sleep = SleepPreventer(tools: tools, console: console)
        do {
            try sleep.start()
        } catch {
            console.error("caffeinate: \(error.localizedDescription); nothing launched")
            return .setupError
        }
        let status = await runChecks(source: source, evidence: evidence, summary: &summary)
        let cleaned = await cleanUp()
        sleep.stop()
        let final: RunExitStatus = !cleaned && status == .success ? .aborted : status
        writeResults(summary, evidence: evidence, cleaned: cleaned, exitStatus: final)
        return final
    }

    private func runChecks(source: URL, evidence: EvidenceStore, summary: inout RunSummary) async -> RunExitStatus {
        do {
            try await CopyPreparer(paths: paths, tools: tools, console: console).prepare(source: source)
            try await FixtureBuilder(paths: paths, tools: tools, console: console).build()
            try await CopyCleaner(paths: paths, tools: tools, console: console).cleanStaleState()
        } catch {
            console.error("setup: \(error.localizedDescription)")
            return (error as? HarnessError)?.isAbort == true ? .aborted : .setupError
        }
        let task = Task { @MainActor in
            try await loop(evidence: evidence)
        }
        let trap = SignalTrap { number in
            console.error("signal \(number): stopping the checks, then cleaning up")
            task.cancel()
        }
        defer { trap.cancel() }
        do {
            summary = try await task.value
        } catch {
            console.error("run: \(error.localizedDescription)")
            summary.abort(error.localizedDescription)
        }
        return summary.exitStatus
    }

    private func loop(evidence: EvidenceStore) async throws -> RunSummary {
        console.line("mode: \(command.mode.rawValue)" + Self.modeNote(command.mode))
        let background = command.mode == .background
        let pid = try await launchCopy(background: background)
        let gate = makeGate(pid: pid)
        let stealWatch = background ? FocusStealWatch(identity: paths.identity, console: console) : nil
        gate.stealWatch = stealWatch
        stealWatch?.start()
        defer { stealWatch?.stop() }
        let context = CheckContext(
            pid: pid, paths: paths, gate: gate, tools: tools, console: console, evidence: evidence,
            appearance: command.appearance
        )
        let regainer = FocusRegainer(gate: gate, console: console)
        let runner = CheckRunner(registry: CheckRegistry(catalog: catalog), context: context, regainer: regainer)
        let starter = FreshStarter(context: context, regainer: regainer, console: console)
        let resumer = CheckResumer(runner: runner, starter: starter, gate: gate, console: console)
        let checks = selectedChecks()
        if command.mode == .focusSafe {
            var summary = await FocusSafeLoop(runner: runner, starter: starter, gate: gate, console: console)
                .run(checks)
            summary.focusTakes = 0
            return summary
        }
        var summary = await runInOrder(checks, resumer: resumer, starter: starter)
        summary.focusTakes = stealWatch.map(\.steals.count) ?? regainer.focusTakes
        if let stealWatch {
            reportSteals(stealWatch)
        }
        return summary
    }

    /// Launches the copy by path in the run's mode and returns its pid.
    private func launchCopy(background: Bool) async throws -> pid_t {
        var options = LaunchOptions(appearance: command.appearance)
        options.activates = command.mode.activatesCopy
        return try await CopyLauncher(
            paths: paths, tools: tools, console: console,
            liveCheckHook: CopyHookPolicy.usesHook(
                mode: command.mode,
                environment: ProcessInfo.processInfo.environment
            ),
            background: background
        ).launch(options)
    }

    /// Runs the checks one after another (classic and background modes) until the last, an abort or a stop.
    private func runInOrder(
        _ checks: [CheckDefinition],
        resumer: CheckResumer,
        starter: FreshStarter
    ) async -> RunSummary {
        var summary = RunSummary()
        for (index, definition) in checks.enumerated() {
            if Task.isCancelled {
                summary.abort("cancelled by a signal")
                break
            }
            let result: CheckResumer.Result
            do {
                result = try await resumer.run(definition)
            } catch {
                let reason = (error is CancellationError) ? "cancelled by a signal" : error.localizedDescription
                console.error("run stops at \(definition.id): \(reason)")
                summary.abort(reason)
                break
            }
            if !record(result, checks: checks, at: index, &summary) {
                break
            }
            if await !freshStart(starter, after: result.step, isLast: index == checks.count - 1, &summary) {
                break
            }
        }
        return summary
    }

    private func reportSteals(_ stealWatch: FocusStealWatch) {
        console.line("background mode: focus taken by the harness \(stealWatch.steals.count) time(s)"
            + (stealWatch.steals.isEmpty ? "" : " (\(stealWatch.steals.joined(separator: ", ")))")
            + "; brought forward by the person \(stealWatch.byThePerson) time(s)")
    }

    private func makeGate(pid: pid_t) -> InputGate {
        InputGate(pid: pid, identity: paths.identity, console: console, mode: command.mode, recovery: focusRecovery())
    }

    /// HARNESSSTUCK: the hosted recovery only in classic mode on the GitHub-hosted runner with the hosted flag
    /// (`HostedRunner.detect`); focus-safe and background runs never activate anything, wherever they run.
    private func focusRecovery() -> FocusRecoveryPolicy {
        let environment = ProcessInfo.processInfo.environment
        let hosted = command.mode == .classic ? HostedRunner.detect(environment: environment) : nil
        if hosted != nil {
            console.line("hosted runner: after a focus loss the copy is re-activated and the check runs again once; "
                + "if the copy still is not frontmost the check is NOT RUN and the run goes on")
        }
        return FocusRecoveryPolicy(hosted: hosted)
    }

    private static func modeNote(_ mode: RunMode) -> String {
        switch mode {
        case .focusSafe: " (nothing is activated; checks that need input wait for focus)"
        case .background: " (nothing is activated; AX actions and the copy's command channel only; steps that need "
            + "the pointer or a frontmost copy are NOT RUN \"needs idle\")"
        case .classic: ""
        }
    }

    /// Records the step (and, after a lock pause past its limit, the remaining checks as NOT RUN with its reason);
    /// `false` when the run stops: a socket of the copy (exit 4), an abort, or that lock limit.
    private func record(
        _ result: CheckResumer.Result,
        checks: [CheckDefinition],
        at index: Int,
        _ summary: inout RunSummary
    ) -> Bool {
        let step = result.step
        summary.record(step.line)
        if let reading = step.network {
            summary.recordNetwork(reading, after: step.line.id)
        }
        console.line(step.line.text)
        if let violation = step.networkViolation {
            console.error("run stops: \(violation)")
            summary.stopForNetwork(violation)
            return false
        }
        if let reason = step.abortReason {
            summary.abort(reason)
            return false
        }
        guard let stop = result.stopReason else { return true }
        for definition in checks.dropFirst(index + 1) {
            summary.record(ResultLine(
                id: definition.id, title: definition.title, outcome: .notRun(stop), screenshotPath: nil,
                manualParts: definition.manualParts
            ))
        }
        return false
    }

    /// The clean start after a broken check; `false` (the run stops, the reason recorded) when it fails.
    private func freshStart(
        _ starter: FreshStarter,
        after step: CheckStep,
        isLast: Bool,
        _ summary: inout RunSummary
    ) async -> Bool {
        do {
            if try await starter.restartIfNeeded(after: step, isLastCheck: isLast) {
                summary.recordFreshRelaunch(after: step.line.id)
            }
            return true
        } catch {
            let reason = "fresh relaunch after \(step.line.id) failed: \(error.localizedDescription)"
            console.error(reason)
            summary.abort(reason)
            return false
        }
    }

    private func selectedChecks() -> [CheckDefinition] {
        guard let ids = command.checks else { return catalog.checks }
        return catalog.selection(ids).checks
    }

    private func evidenceFolder() -> URL {
        if let evidence = command.evidence {
            return URL(fileURLWithPath: evidence, isDirectory: true)
        }
        let root = paths.evidenceRoot(round: command.round)
        let name = EvidenceNaming.uniqueFolderName(for: Date(), timeZone: .current) { name in
            FileManager.default.fileExists(atPath: root.appendingPathComponent(name, isDirectory: true).path)
        }
        return root.appendingPathComponent(name, isDirectory: true)
    }

    private func cleanUp() async -> Bool {
        do {
            try await CopyCleaner(paths: paths, tools: tools, console: console).clean()
            return true
        } catch {
            console.error("cleanup: \(error.localizedDescription)")
            return false
        }
    }

    private func writeResults(
        _ summary: RunSummary,
        evidence: EvidenceStore,
        cleaned: Bool,
        exitStatus: RunExitStatus
    ) {
        let header = [
            "app: \(command.app ?? "-")", "copy: \(paths.identity.bundleID)",
            "appearance: \(command.appearance.rawValue)", "mode: \(command.mode.rawValue)",
            "cleanup: \(cleaned ? "done" : "INCOMPLETE")",
        ]
        do {
            try evidence.writeResults(summary, header: header, exitStatus: exitStatus)
            console.line("results: \(evidence.folder.path)")
        } catch {
            console.error("results: \(error.localizedDescription)")
        }
        console.line(summary.footer(exitStatus: exitStatus))
    }
}
