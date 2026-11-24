import AppKit
import LiveCheckCore

/// Before each implemented check, applies `FocusRegainPolicy`: when the copy is not frontmost, one `activate()` of the
/// verified `NSRunningApplication` of the copy's PID (bundle id checked), a bounded wait (`Timing.reactivateWait`),
/// and "re-activated the copy (n of 2)" in the log; when the copy still is not frontmost, a wait for it
/// (`FocusWaiter`, at most `Timing.focusWaitLimit`) before the check is NOT RUN. At most `Limits.maxReactivations` per
/// run. The only file that
/// activates the copy (enforced by `SourceRulesTests`); the launch itself is the run's first activation.
@MainActor
final class FocusRegainer {
    private let gate: InputGate
    private let console: Console
    private var policy = FocusRegainPolicy()

    init(gate: InputGate, console: Console) {
        self.gate = gate
        self.console = console
    }

    var reactivations: Int {
        policy.reactivations
    }

    var hasReactivationLeft: Bool {
        policy.hasReactivationLeft
    }

    /// Times the run took the user's focus: the launch, plus every re-activation (before a check, or a fresh
    /// relaunch while the copy was not frontmost). Launches while the copy was frontmost take no focus.
    var focusTakes: Int {
        1 + policy.reactivations
    }

    /// A fresh relaunch that will activate the copy while it is not frontmost takes one re-activation.
    func useReactivationForRelaunch() -> Bool {
        policy.useReactivation()
    }

    /// `.proceed`, `.notRun(reason)` (a loss was counted) or `.abortRun(reason)`. A copy that is not frontmost (with no
    /// re-activation left, or still after the one re-activation) is first waited for (`FocusWaiter`, brief LC2-p5 item
    /// 5): nothing else is ever activated. Throws `CheckInterrupted(.screenLocked)` when the screen locks meanwhile.
    func ensureFrontmost() async throws -> FocusRegainDecision {
        var waited: String?
        if !isCopyFrontmost, !policy.hasReactivationLeft, !gate.focusGuard.isExhausted {
            waited = try await waitForCopy()
        }
        let frontmost = gate.frontmostBundleID
        let decision = gate.updateFocusGuard { focusGuard in
            policy.beforeCheck(frontmostBundleID: frontmost, focusGuard: &focusGuard)
        }
        guard case let .reactivate(attempt, limit) = decision else {
            log(decision, frontmost: frontmost)
            return Self.detailed(decision, waited)
        }
        try activateCopy()
        console.line("re-activated the copy (\(attempt) of \(limit)); frontmost was \(frontmost ?? "none")")
        let expected = gate.identity.bundleID
        _ = try await Waiter.until(timeout: Timing.reactivateWait) { gate.frontmostBundleID == expected }
        if !isCopyFrontmost {
            waited = try await waitForCopy()
        }
        let now = gate.frontmostBundleID
        let after = gate.updateFocusGuard { focusGuard in
            policy.afterReactivation(frontmostBundleID: now, focusGuard: &focusGuard)
        }
        log(after, frontmost: now)
        return Self.detailed(after, waited)
    }

    /// A NOT RUN after a wait that gave up says so (the reason keeps the "copy not frontmost" prefix).
    private static func detailed(_ decision: FocusRegainDecision, _ waited: String?) -> FocusRegainDecision {
        guard case .notRun = decision, let waited else { return decision }
        return .notRun(waited)
    }

    private var isCopyFrontmost: Bool {
        gate.identity.isCopy(bundleID: gate.frontmostBundleID)
    }

    /// Waits for the copy: `nil` when it is frontmost, the give-up reason otherwise (the policy then counts the loss).
    private func waitForCopy() async throws -> String? {
        switch try await FocusWaiter(gate: gate, console: console).waitForCopy() {
        case .frontmost: nil
        case let .gaveUp(reason): reason
        case .locked: throw CheckInterrupted(kind: .interruption(.screenLocked))
        }
    }

    private func activateCopy() throws {
        let pid = gate.pid
        guard let app = NSRunningApplication(processIdentifier: pid), !app.isTerminated else {
            throw HarnessError.copyDied
        }
        guard gate.identity.isCopy(bundleID: app.bundleIdentifier) else {
            throw HarnessError
                .safetyRefusal("pid \(pid) is \(app.bundleIdentifier ?? "no bundle id"); not activating it")
        }
        app.activate(options: [])
    }

    private func log(_ decision: FocusRegainDecision, frontmost: String?) {
        switch decision {
        case .proceed, .reactivate:
            return
        case let .notRun(reason):
            console.line("\(reason) (frontmost: \(frontmost ?? "none"), losses: \(gate.focusGuard.losses))")
        case let .abortRun(reason):
            console.line("run stops: \(reason)")
        }
    }
}
