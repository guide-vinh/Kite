import Foundation
import LiveCheckCore

/// `guard-selftest`: prints every frontmost reading the guard uses (with the Accessibility error code), proves that
/// the main run loop runs while the CLI awaits (so NSWorkspace's cached frontmost app is kept fresh by its
/// notifications), then evaluates `FocusGuard` once against the real frontmost app while the copy is not running and
/// requires a refusal. Sends nothing.
@MainActor
struct GuardSelfTest {
    let identity: CopyIdentity
    let console: Console

    func run() async throws {
        let reader = FrontmostAppReader(identity: identity)
        let accessibility = reader.accessibilityReading
        let workspace = reader.workspaceBundleID
        let windowServer = reader.windowServerBundleID
        let combined = FrontmostResolution.combined(
            [accessibility.bundleID, workspace, windowServer], copyBundleID: identity.bundleID
        )
        console.step("guard-selftest")
        let axText = accessibility.bundleID ?? "unavailable (AXError \(accessibility.errorCode))"
        console.line("frontmost (Accessibility): \(axText)")
        console.line("frontmost (NSWorkspace): \(workspace ?? "unavailable")")
        console.line("frontmost (window server front window owner): \(windowServer ?? "unavailable")")
        try await requireMainRunLoop()
        var focusGuard = FocusGuard(identity: identity)
        let decision = focusGuard.evaluate(frontmostBundleID: combined)
        console.line("FocusGuard(\(identity.bundleID)) with frontmost \(combined ?? "none"): \(decision)")
        guard decision != .proceed else {
            throw HarnessError.selfTestFailed("the guard allowed input although the copy is not running")
        }
        console.line("guard-selftest: OK, input refused")
    }

    /// A timer on the main run loop must fire while this task awaits: then the run loop also delivers the workspace
    /// notifications that update `NSWorkspace.frontmostApplication`.
    private func requireMainRunLoop() async throws {
        let flag = TimeoutFlag()
        let timer = Timer(timeInterval: Timing.runLoopProbeDelay.timeInterval, repeats: false) { _ in flag.set() }
        RunLoop.main.add(timer, forMode: .common)
        let fired = try await Waiter.until(timeout: Timing.runLoopProbeWait) { flag.isSet }
        timer.invalidate()
        console.line("main run loop processes sources while the CLI awaits: \(fired ? "yes" : "NO")")
        guard fired else {
            throw HarnessError.selfTestFailed("the main run loop did not run; NSWorkspace readings could be stale")
        }
    }
}
