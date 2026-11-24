import ApplicationServices
import Foundation
import LiveCheckCore

/// `run`: the live run. Refuses without the heavy lock, and with the screen locked or the session off the console
/// (exit 3, nothing launched); a lock seen before a later check stops the run (exit 2, cleanup as on abort).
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
        let status = await runChecks(source: source, evidence: evidence, summary: &summary)
        let cleaned = await cleanUp()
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
        let pid = try await CopyLauncher(paths: paths, tools: tools, console: console)
            .launch(appearance: command.appearance)
        let gate = InputGate(pid: pid, identity: paths.identity, console: console)
        let context = CheckContext(
            pid: pid, paths: paths, gate: gate, tools: tools, console: console, evidence: evidence,
            appearance: command.appearance
        )
        let regainer = FocusRegainer(gate: gate, console: console)
        let runner = CheckRunner(registry: CheckRegistry(catalog: catalog), context: context, regainer: regainer)
        let starter = FreshStarter(context: context, regainer: regainer, console: console)
        var summary = RunSummary()
        let checks = selectedChecks()
        for (index, definition) in checks.enumerated() {
            if Task.isCancelled {
                summary.abort("cancelled by a signal")
                break
            }
            let session = SessionReader.current()
            guard session.isUsable else {
                console.error("run stops: \(SessionLockState.lockedReason) (\(session.summary))")
                summary.abort(SessionLockState.lockedReason)
                break
            }
            let step = await runner.run(definition)
            summary.record(step.line)
            if let reading = step.network {
                summary.recordNetwork(reading, after: step.line.id)
            }
            console.line(step.line.text)
            if let reason = step.abortReason {
                summary.abort(reason)
                break
            }
            if await !freshStart(starter, after: step, isLast: index == checks.count - 1, &summary) {
                break
            }
        }
        summary.focusTakes = regainer.focusTakes
        return summary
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
        let name = EvidenceNaming.folderName(for: Date(), timeZone: .current)
        return paths.evidenceRoot(round: command.round).appendingPathComponent(name, isDirectory: true)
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
            "appearance: \(command.appearance.rawValue)", "cleanup: \(cleaned ? "done" : "INCOMPLETE")",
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
