import Foundation
import LiveCheckCore

/// One check of the run with the lock pause and the focus wait around it (brief LC2-p5 items 4 and 5). Before the
/// check: a locked screen pauses the run (`LockPauser`). When the check is interrupted (a lock, or another app
/// frontmost): pause while locked, wait for the copy to be frontmost again (`FocusWaiter`, never activating anything),
/// relaunch it fresh (`FreshStarter.restartForResume`) and run the check again from its start, at most
/// `Limits.maxCheckResumes` times. A wait that gives up makes the check NOT RUN with the reason (never FAIL); a lock
/// pause past its limit also stops the run (`stopReason`: the remaining checks are NOT RUN with it).
/// HARNESSSTUCK: on the GitHub-hosted runner only (`FocusRecoveryPolicy` with a `HostedRunner`), a focus loss
/// re-activates the copy instead of waiting (`FocusRegainer.reactivateHosted`) and the check runs again once; a copy
/// that still is not frontmost makes this check NOT RUN with the reason, and the next checks go on.
@MainActor
struct CheckResumer {
    struct Result {
        let step: CheckStep
        /// Set when a lock outlasted `Timing.lockPauseLimit`: the remaining checks are NOT RUN with this reason.
        let stopReason: String?
    }

    let runner: CheckRunner
    let starter: FreshStarter
    let gate: InputGate
    let console: Console

    private var recovery: FocusRecoveryPolicy {
        gate.recovery
    }

    func run(_ definition: CheckDefinition) async throws -> Result {
        let pauser = LockPauser(console: console)
        if let reason = try await pauser.waitForUnlock() {
            return Result(step: runner.notRunStep(definition, reason), stopReason: reason)
        }
        var step = await runner.run(definition)
        var resumes = 0
        while let interruption = step.interruption {
            guard CheckInterruption.mayResume(after: resumes, limit: recovery.maxResumes) else {
                return Result(step: notRun(definition, interruption.exhaustedReason(resumes: resumes)), stopReason: nil)
            }
            resumes += 1
            console.line("\(definition.id): \(interruption.summary); resuming from its start "
                + "(\(resumes) of \(recovery.maxResumes))")
            switch try await waitUntilReady(pauser, after: interruption) {
            case .ready:
                break
            case let .lockLimit(reason):
                return Result(step: notRun(definition, reason), stopReason: reason)
            case let .focusGaveUp(reason):
                return Result(step: notRun(definition, reason), stopReason: nil)
            }
            try await starter.restartForResume(of: definition.id)
            step = await runner.run(definition)
        }
        return Result(step: step, stopReason: nil)
    }

    private enum Readiness {
        case ready
        case lockLimit(String)
        case focusGaveUp(String)
    }

    /// Ready once the session is unlocked and the copy frontmost; else why not. On the hosted runner a focus loss
    /// re-activates the copy rather than waiting for it.
    private func waitUntilReady(_ pauser: LockPauser, after interruption: CheckInterruption) async throws -> Readiness {
        while true {
            if let reason = try await pauser.waitForUnlock() {
                return .lockLimit(reason)
            }
            if case .focusLost = interruption, let hosted = recovery.hosted,
               !gate.identity.isCopy(bundleID: gate.frontmostBundleID)
            {
                switch try await starter.regainer.reactivateHosted(hosted) {
                case .retry: return .ready
                case let .notRun(reason): return .focusGaveUp(reason)
                }
            }
            switch try await FocusWaiter(gate: gate, console: console, policy: recovery.waitPolicy).waitForCopy() {
            case .frontmost: return .ready
            case let .gaveUp(reason): return .focusGaveUp(reason)
            case .locked: continue
            }
        }
    }

    private func notRun(_ definition: CheckDefinition, _ reason: String) -> CheckStep {
        console.line("\(definition.id): NOT RUN: \(reason)")
        return runner.notRunStep(definition, reason)
    }
}
