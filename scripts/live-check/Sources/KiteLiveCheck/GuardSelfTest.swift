import Foundation
import LiveCheckCore

/// `guard-selftest`: evaluates `FocusGuard` once against the real frontmost app while the copy is not running, and
/// requires a refusal. Sends nothing.
@MainActor
struct GuardSelfTest {
    let identity: CopyIdentity
    let console: Console

    func run() throws {
        let reader = FrontmostAppReader(identity: identity)
        let accessibility = reader.accessibilityBundleID
        let workspace = reader.workspaceBundleID
        let combined = FrontmostResolution.combined(
            accessibility: accessibility, workspace: workspace, copyBundleID: identity.bundleID
        )
        console.step("guard-selftest")
        console.line("frontmost (Accessibility): \(accessibility ?? "unavailable")")
        console.line("frontmost (NSWorkspace): \(workspace ?? "unavailable")")
        var focusGuard = FocusGuard(identity: identity)
        let decision = focusGuard.evaluate(frontmostBundleID: combined)
        console.line("FocusGuard(\(identity.bundleID)) with frontmost \(combined ?? "none"): \(decision)")
        guard decision != .proceed else {
            throw HarnessError.selfTestFailed("the guard allowed input although the copy is not running")
        }
        console.line("guard-selftest: OK, input refused")
    }
}
