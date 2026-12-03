import Foundation
import LiveCheckCore

/// Clean start after a broken check (`FreshStartPolicy`): quits the copy by its verified PID (a normal quit only while
/// it is frontmost, else `forceTerminate()`; `CopyTerminator.quitForCleanup`), removes its preferences and saved
/// state (`CopyCleaner.cleanStaleState`; the copy stays), and launches it again with the run's appearance, logged
/// "fresh relaunch after <id>". A launch that activates the copy while it was not frontmost takes one of the run's
/// re-activations (`FocusRegainer`).
@MainActor
struct FreshStarter {
    let context: CheckContext
    let regainer: FocusRegainer
    let console: Console

    /// `true` when the copy was relaunched. Throws when the quit, the cleanup or the launch fails (the run stops).
    func restartIfNeeded(after step: CheckStep, isLastCheck: Bool) async throws -> Bool {
        let wasFrontmost = context.identity.isCopy(bundleID: context.gate.frontmostBundleID)
        let decision = FreshStartPolicy.decide(
            after: step.line.outcome,
            isLastCheck: isLastCheck,
            runStops: step.abortReason != nil,
            copyWasFrontmost: wasFrontmost,
            hasReactivationLeft: regainer.hasReactivationLeft
        )
        guard case let .relaunch(activates, usesReactivation) = decision else { return false }
        try await relaunch(
            activates: activates,
            usesReactivation: usesReactivation,
            after: step.line.id,
            label: step.line.outcome.status
        )
        return true
    }

    /// Before a check interrupted by a lock or a focus loss runs again from its start (`CheckResumer`): the same clean
    /// start as after a broken check.
    func restartForResume(of id: String) async throws {
        let decision = FreshStartPolicy.decide(
            after: .fail("interrupted"),
            isLastCheck: false,
            runStops: false,
            copyWasFrontmost: context.identity.isCopy(bundleID: context.gate.frontmostBundleID),
            hasReactivationLeft: regainer.hasReactivationLeft
        )
        guard case let .relaunch(activates, usesReactivation) = decision else { return }
        try await relaunch(activates: activates, usesReactivation: usesReactivation, after: id, label: "interrupted")
    }

    private func relaunch(activates: Bool, usesReactivation: Bool, after id: String, label: String) async throws {
        guard context.gate.mode.activatesCopy else {
            let mode = context.gate.mode.rawValue
            console.line("fresh relaunch after \(id) (\(label)); \(mode): launched without activating")
            try await CopyCleaner(paths: context.paths, tools: context.tools, console: console).cleanStaleState()
            try await context.relaunch(activates: false)
            return
        }
        let activating = activates && (!usesReactivation || regainer.useReactivationForRelaunch())
        let how = switch (activating, usesReactivation) {
        case (true, true): "activating it uses re-activation \(regainer.reactivations) of \(Limits.maxReactivations)"
        case (true, false): "the copy was frontmost: no re-activation used"
        case (false, _): "no re-activation left: launched without activating"
        }
        console.line("fresh relaunch after \(id) (\(label)); \(how)")
        try await CopyCleaner(paths: context.paths, tools: context.tools, console: console).cleanStaleState()
        try await context.relaunch(activates: activating)
    }
}
