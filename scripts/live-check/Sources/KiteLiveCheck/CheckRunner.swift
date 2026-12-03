import Foundation
import LiveCheckCore

/// Runs one catalog entry: prerequisite and implementation lookup, the bounded focus regain (`FocusRegainer`, which
/// waits for the copy rather than giving up at once), the run bounded by the entry's `timeout` with `CheckWatch`
/// beside it, error mapping (a lock or a focus loss → `interruption`, run again by `CheckResumer`; a socket → the run
/// stops, exit 4; too many losses / safety / dead copy / signal → abort), then a window screenshot and a network
/// sample of the copy's process tree (any socket stops the run, brief LC2-p5). Each row starts
/// without remembered terminal tabs (`RowStartCleaner`, brief HARNESS3).
@MainActor
struct CheckRunner {
    let registry: CheckRegistry
    let context: CheckContext
    let regainer: FocusRegainer

    /// What `outcome(of:timeout:)` found.
    private struct Ending {
        var outcome: CheckOutcome
        var abort: String?
        var interruption: CheckInterruption?
        var network: String?
    }

    /// The check's step, then the run-wide network watch: while the copy runs, one `lsof` sample of its process tree
    /// whose text ("network: none" or the sockets) is appended to the result line and kept in the step.
    func run(_ definition: CheckDefinition) async -> CheckStep {
        let step = await runCheck(definition)
        guard context.copyIsAlive else { return step }
        let reading = await NetworkProbe(tools: context.tools).sample(pid: context.pid)
        let line = step.line
        let violation = step.networkViolation ?? NetworkAssert.violation(reading)
        var outcome = Self.appending(reading.summary, to: line.outcome)
        if step.networkViolation == nil, let violation {
            outcome = .fail("\(violation); \(Self.text(of: outcome))")
        }
        let watched = ResultLine(
            id: line.id, title: line.title, outcome: outcome,
            screenshotPath: line.screenshotPath, manualParts: line.manualParts
        )
        var watchedStep = CheckStep(
            line: watched, abortReason: violation ?? step.abortReason, network: reading,
            interruption: violation == nil ? step.interruption : nil, networkViolation: violation
        )
        watchedStep.queuedAfterStart = step.queuedAfterStart
        return watchedStep
    }

    /// Whether running `definition` would act on the copy at all: an automated check with an implementation. The others
    /// (needs a person, not run, no implementation yet) end before any launch-dependent step.
    func touchesCopy(_ definition: CheckDefinition) -> Bool {
        let requirement = definition.effectiveRequirement { relative in
            FileManager.default.fileExists(atPath: context.paths.root.appendingPathComponent(relative).path)
        }
        return requirement == .automated && registry.implementation(for: definition.id) != nil
    }

    /// The NOT RUN step for `definition` with `reason` (a lock pause or a focus wait gave up).
    func notRunStep(_ definition: CheckDefinition, _ reason: String) -> CheckStep {
        step(definition, .notRun(reason), screenshot: nil)
    }

    private func runCheck(_ definition: CheckDefinition) async -> CheckStep {
        let requirement = definition.effectiveRequirement { relative in
            FileManager.default.fileExists(atPath: context.paths.root.appendingPathComponent(relative).path)
        }
        if case let .needsPerson(reason) = requirement {
            return step(definition, .needsPerson(reason), screenshot: nil)
        }
        if case let .notRun(reason) = requirement {
            return step(definition, .notRun(reason), screenshot: nil)
        }
        guard let check = registry.implementation(for: definition.id) else {
            return step(definition, .noImplementation, screenshot: nil)
        }
        guard context.copyIsAlive else {
            return step(definition, .notRun("the copy is not running"), screenshot: nil, abort: "the copy died")
        }
        context.currentCheckID = definition.id
        context.failureScreenshot = nil
        context.resultScreenshot = nil
        // Focus-safe mode never activates anything: `FocusSafeLoop` decided before the start (brief LC4).
        if context.gate.mode == .classic, let refused = await regainFocus(definition) {
            return refused
        }
        context.log("start: \(definition.title)")
        do {
            try await RowStartCleaner(context: context).clean()
        } catch {
            return step(definition, .fail(error.localizedDescription), screenshot: nil)
        }
        let refusalsBefore = context.gate.focusRefusals
        var ending = await outcome(of: check, timeout: definition.timeout)
        if context.gate.focusRefusals > refusalsBefore, ending.outcome.status != "QUEUED", ending.abort == nil {
            ending.outcome = .queued(FocusQueuePolicy.queuedReason(frontmostBundleID: context.gate.frontmostBundleID)
                + " (input refused part way; the check's own verdict was: \(ending.outcome.status))")
        }
        if ending.outcome.isFailure, let hang = await CopyHangProbe(context: context).noteIfUnresponsive() {
            context.log(hang)
            ending.outcome = .fail("\(ending.outcome.reason); \(hang)")
        }
        let shot = ending.interruption == nil ? await afterCheckScreenshot(ending.outcome) : nil
        var result = step(
            definition, ending.outcome, screenshot: shot,
            abort: ending.abort ?? (context.copyIsAlive ? nil : "the copy died")
        )
        result.interruption = ending.interruption
        result.networkViolation = ending.network
        result.queuedAfterStart = ending.outcome.status == "QUEUED"
        return result
    }

    /// The check's own failure shot of its project window (taken before its cleanup), else its own result shot of that
    /// window, else one taken now.
    private func afterCheckScreenshot(_ outcome: CheckOutcome) async -> ScreenshotResult {
        if outcome.isFailure, let shot = context.failureScreenshot {
            return shot
        }
        if let shot = context.resultScreenshot {
            return shot
        }
        return await context.screenshot()
    }

    /// `nil` = the copy is frontmost (perhaps after one re-activation or a wait); otherwise the check's step.
    private func regainFocus(_ definition: CheckDefinition) async -> CheckStep? {
        do {
            switch try await regainer.ensureFrontmost() {
            case .proceed, .reactivate:
                return nil
            case let .notRun(reason):
                return step(definition, .notRun(reason), screenshot: nil)
            case let .abortRun(reason):
                return step(definition, .notRun(reason), screenshot: nil, abort: reason)
            }
        } catch let error as CheckInterrupted {
            var result = step(definition, .notRun(error.localizedDescription), screenshot: nil)
            if case let .interruption(interruption) = error.kind {
                result.interruption = interruption
            }
            return result
        } catch is CancellationError {
            return step(definition, .notRun("cancelled"), screenshot: nil, abort: "cancelled by a signal")
        } catch let error as HarnessError where error.isAbort {
            let reason = error.localizedDescription
            return step(definition, .notRun(reason), screenshot: nil, abort: reason)
        } catch {
            return step(definition, .notRun(error.localizedDescription), screenshot: nil)
        }
    }

    private func outcome(of check: any Check, timeout: Duration) async -> Ending {
        let context = context
        do {
            let outcome = try await withThrowingTaskGroup(of: CheckOutcome.self) { group in
                group.addTask { try await check.run(context) }
                group.addTask { try await CheckWatch(context: context).watch() }
                group.addTask {
                    try await Task.sleep(for: timeout)
                    throw CheckTimedOut(timeout: timeout)
                }
                defer { group.cancelAll() }
                guard let first = try await group.next() else { throw CheckTimedOut(timeout: timeout) }
                return first
            }
            return Ending(outcome: outcome)
        } catch {
            return Self.ending(for: error)
        }
    }

    private static func ending(for error: any Error) -> Ending {
        switch error {
        case let error as CheckInterrupted:
            switch error.kind {
            case let .interruption(interruption):
                Ending(outcome: .notRun(interruption.summary), interruption: interruption)
            case let .network(reason):
                Ending(outcome: .fail(reason), abort: reason, network: reason)
            }
        case InputGateError.screenLocked:
            Ending(outcome: .notRun(SessionLockState.lockedReason), interruption: .screenLocked)
        case let InputGateError.focusLost(reason):
            Ending(outcome: .notRun(reason), interruption: .focusLost(reason))
        case let InputGateError.needsFocus(reason):
            Ending(outcome: .queued(reason))
        case let InputGateError.needsIdle(reason):
            Ending(outcome: .notRun(reason))
        case let InputGateError.runAborted(reason):
            Ending(outcome: .fail(reason), abort: reason)
        case let error as HarnessError where error.isAbort:
            Ending(outcome: .fail(error.localizedDescription), abort: error.localizedDescription)
        case is CancellationError:
            Ending(outcome: .notRun("cancelled"), abort: "cancelled by a signal")
        default:
            Ending(outcome: .fail(error.localizedDescription))
        }
    }

    private func step(
        _ definition: CheckDefinition,
        _ outcome: CheckOutcome,
        screenshot: ScreenshotResult?,
        abort: String? = nil
    ) -> CheckStep {
        var final = outcome
        if let note = screenshot?.note {
            final = Self.appending(note, to: outcome)
        }
        let line = ResultLine(
            id: definition.id, title: definition.title, outcome: final,
            screenshotPath: screenshot?.url?.path, manualParts: definition.manualParts
        )
        return CheckStep(line: line, abortReason: abort)
    }

    private static func appending(_ note: String, to outcome: CheckOutcome) -> CheckOutcome {
        switch outcome {
        case let .pass(text): .pass("\(text); \(note)")
        case let .fail(text): .fail("\(text); \(note)")
        case let .needsPerson(text): .needsPerson("\(text); \(note)")
        case let .notRun(text): .notRun("\(text); \(note)")
        case let .queued(text): .queued("\(text); \(note)")
        }
    }

    private static func text(of outcome: CheckOutcome) -> String {
        switch outcome {
        case let .pass(text), let .fail(text), let .needsPerson(text), let .notRun(text), let .queued(text): text
        }
    }
}
