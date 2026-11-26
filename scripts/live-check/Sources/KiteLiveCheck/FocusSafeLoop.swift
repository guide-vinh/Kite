import Foundation
import LiveCheckCore

/// The check loop of `run --mode focus-safe` (the default, brief LC4). Never activates anything.
/// First pass, in catalog order: a locked screen pauses (`LockPauser`); a read-only check (`CheckInputNeed`), or one
/// that does not touch the copy (needs a person, not run, no implementation), runs whatever is frontmost; a check that
/// needs input runs only while the copy is frontmost (read fresh), else it is queued. A check refused input part way
/// (`InputGateError.needsFocus`) is queued too and the copy is relaunched fresh (without activating it).
/// Queue pass: while checks are queued, poll every `Timing.focusWaitPoll`; whenever the copy is frontmost, run the
/// next one; after `Timing.focusQueueLimit` of waiting (lock pauses excluded) the rest is QUEUED, "waiting for focus".
@MainActor
struct FocusSafeLoop {
    let runner: CheckRunner
    let starter: FreshStarter
    let gate: InputGate
    let console: Console
    var policy = FocusQueuePolicy()

    private enum Stop: Error {
        case run
    }

    func run(_ checks: [CheckDefinition]) async -> RunSummary {
        var summary = RunSummary()
        var queue: [CheckDefinition] = []
        do {
            try await firstPass(checks, queue: &queue, summary: &summary)
            try await queuePass(&queue, summary: &summary)
        } catch is Stop {
            // The reason is in the summary already.
        } catch {
            let reason = (error is CancellationError) ? "cancelled by a signal" : error.localizedDescription
            console.error("run stops: \(reason)")
            summary.abort(reason)
        }
        let recorded = Set(summary.lines.map(\.id))
        for definition in queue where !recorded.contains(definition.id) {
            summary.record(line(definition, .queued(FocusQueuePolicy.queuedReason(frontmostBundleID: front))))
        }
        return summary
    }

    private func firstPass(
        _ checks: [CheckDefinition],
        queue: inout [CheckDefinition],
        summary: inout RunSummary
    ) async throws {
        var index = 0
        while index < checks.count {
            try Task.checkCancellation()
            let definition = checks[index]
            let need = runner.touchesCopy(definition) ? CheckInputNeed.of(definition.id) : .readOnly
            switch policy.start(need, frontmostBundleID: front, copyBundleID: copyID, sessionUsable: usable) {
            case .pauseLocked:
                try await pauseWhileLocked(remaining: Array(checks[index...]) + queue, &summary)
                continue
            case let .queue(reason):
                console.line("QUEUED | \(definition.id) | \(reason)")
                queue.append(definition)
            case .run:
                try await attempt(definition, need: need, queue: &queue, summary: &summary)
            }
            index += 1
        }
    }

    private func queuePass(_ queue: inout [CheckDefinition], summary: inout RunSummary) async throws {
        guard !queue.isEmpty else { return }
        console.line("queue: \(queue.count) checks waiting for focus (\(queue.map(\.id).joined(separator: ", "))); "
            + "polling every \(policy.poll), at most \(policy.limit); nothing is activated")
        var waited: Duration = .zero
        var tries: [String: Int] = [:]
        while let next = queue.first {
            try Task.checkCancellation()
            switch policy.next(frontmostBundleID: front, copyBundleID: copyID, sessionUsable: usable, waited: waited) {
            case .runNext:
                queue.removeFirst()
                tries[next.id, default: 0] += 1
                if tries[next.id, default: 0] > Limits.maxCheckResumes + 1 {
                    summary.record(line(next, .queued("\(CheckOutcome.waitingForFocus): focus left the copy "
                            + "during each of \(Limits.maxCheckResumes + 1) tries")))
                    continue
                }
                try await attempt(next, need: .needsInput, queue: &queue, summary: &summary)
            case .pauseLocked:
                try await pauseWhileLocked(remaining: queue, &summary)
            case .wait:
                try await Waiter.pause(policy.poll)
                waited += policy.poll
            case let .stop(reason):
                console.line("queue: \(reason)")
                for definition in queue {
                    summary.record(line(definition, .queued(reason)))
                }
                queue.removeAll()
            }
        }
    }

    /// One run of `definition` (resumed after a lock), recorded or queued again.
    private func attempt(
        _ definition: CheckDefinition,
        need: CheckInputNeed,
        queue: inout [CheckDefinition],
        summary: inout RunSummary
    ) async throws {
        let step = try await runResumingAfterLock(definition)
        if case let .queued(reason) = step.line.outcome {
            let declared = need == .readOnly && runner.touchesCopy(definition) ? " (declared read-only)" : ""
            console.line("QUEUED | \(definition.id) | asked for input\(declared): \(reason)")
            queue.append(definition)
            if step.queuedAfterStart {
                try await starter.restartForResume(of: definition.id)
            }
            return
        }
        try record(step, &summary)
        if try await starter.restartIfNeeded(after: step, isLastCheck: false) {
            summary.recordFreshRelaunch(after: step.line.id)
        }
    }

    private func runResumingAfterLock(_ definition: CheckDefinition) async throws -> CheckStep {
        var step = await runner.run(definition)
        var resumes = 0
        while let interruption = step.interruption {
            guard CheckInterruption.mayResume(after: resumes) else {
                return runner.notRunStep(definition, interruption.exhaustedReason(resumes: resumes))
            }
            resumes += 1
            console.line("\(definition.id): \(interruption.summary); resuming from its start")
            if let reason = try await LockPauser(console: console).waitForUnlock() {
                return runner.notRunStep(definition, reason)
            }
            try await starter.restartForResume(of: definition.id)
            step = await runner.run(definition)
        }
        return step
    }

    private func record(_ step: CheckStep, _ summary: inout RunSummary) throws {
        summary.record(step.line)
        if let reading = step.network {
            summary.recordNetwork(reading, after: step.line.id)
        }
        console.line(step.line.text)
        if let violation = step.networkViolation {
            console.error("run stops: \(violation)")
            summary.stopForNetwork(violation)
            throw Stop.run
        }
        if let reason = step.abortReason {
            summary.abort(reason)
            throw Stop.run
        }
    }

    /// A hard pause while the screen is locked; past `Timing.lockPauseLimit` the remaining checks are NOT RUN.
    private func pauseWhileLocked(remaining: [CheckDefinition], _ summary: inout RunSummary) async throws {
        guard let reason = try await LockPauser(console: console).waitForUnlock() else { return }
        for definition in remaining {
            summary.record(line(definition, .notRun(reason)))
        }
        summary.abort(reason)
        throw Stop.run
    }

    private func line(_ definition: CheckDefinition, _ outcome: CheckOutcome) -> ResultLine {
        ResultLine(
            id: definition.id, title: definition.title, outcome: outcome, screenshotPath: nil,
            manualParts: definition.manualParts
        )
    }

    private var front: String? {
        gate.frontmostBundleID
    }

    private var copyID: String {
        gate.identity.bundleID
    }

    private var usable: Bool {
        SessionReader.current().isUsable
    }
}
