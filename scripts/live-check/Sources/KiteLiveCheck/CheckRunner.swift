import Foundation
import LiveCheckCore

/// Runs one catalog entry: prerequisite and implementation lookup, the bounded focus regain (`FocusRegainer`), the run
/// bounded by the entry's `timeout`, error mapping (focus lost → fail, too many losses / safety / dead copy / signal →
/// abort), then a window screenshot and a network sample of the copy's PID.
@MainActor
struct CheckRunner {
    let registry: CheckRegistry
    let context: CheckContext
    let regainer: FocusRegainer

    /// The check's step, then the run-wide network watch: while the copy runs, one `lsof` sample of its PID whose
    /// text ("network: none" or the sockets) is appended to the result line and kept in the step.
    func run(_ definition: CheckDefinition) async -> CheckStep {
        let step = await runCheck(definition)
        guard context.copyIsAlive else { return step }
        let reading = await NetworkProbe(tools: context.tools).sample(pid: context.pid)
        let line = step.line
        let watched = ResultLine(
            id: line.id, title: line.title, outcome: Self.appending(reading.summary, to: line.outcome),
            screenshotPath: line.screenshotPath, manualParts: line.manualParts
        )
        return CheckStep(line: watched, abortReason: step.abortReason, network: reading)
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
        if let refused = await regainFocus(definition) {
            return refused
        }
        context.log("start: \(definition.title)")
        let (outcome, abort) = await outcome(of: check, timeout: definition.timeout)
        let shot = await context.screenshot()
        return step(
            definition,
            outcome,
            screenshot: shot,
            abort: abort ?? (context.copyIsAlive ? nil : "the copy died")
        )
    }

    /// `nil` = the copy is frontmost (perhaps after one re-activation); otherwise the check's not-run step.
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
        } catch is CancellationError {
            return step(definition, .notRun("cancelled"), screenshot: nil, abort: "cancelled by a signal")
        } catch let error as HarnessError where error.isAbort {
            return step(
                definition,
                .notRun(error.localizedDescription),
                screenshot: nil,
                abort: error.localizedDescription
            )
        } catch {
            return step(definition, .notRun(error.localizedDescription), screenshot: nil)
        }
    }

    private func outcome(of check: any Check, timeout: Duration) async -> (CheckOutcome, String?) {
        let context = context
        do {
            let outcome = try await withThrowingTaskGroup(of: CheckOutcome.self) { group in
                group.addTask { try await check.run(context) }
                group.addTask {
                    try await Task.sleep(for: timeout)
                    throw CheckTimedOut(timeout: timeout)
                }
                defer { group.cancelAll() }
                guard let first = try await group.next() else { throw CheckTimedOut(timeout: timeout) }
                return first
            }
            return (outcome, nil)
        } catch let error as InputGateError {
            if case let .runAborted(reason) = error {
                return (.fail(reason), reason)
            }
            return (.fail(error.localizedDescription), nil)
        } catch let error as HarnessError where error.isAbort {
            return (.fail(error.localizedDescription), error.localizedDescription)
        } catch is CancellationError {
            return (.notRun("cancelled"), "cancelled by a signal")
        } catch {
            return (.fail(error.localizedDescription), nil)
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
        }
    }
}
