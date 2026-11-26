import LiveCheckCore
import Testing

struct FocusGuardTests {
    let identity = CopyIdentity()

    @Test func copyFrontmostProceedsWithoutCountingALoss() {
        var focusGuard = FocusGuard(identity: identity)
        #expect(focusGuard.evaluate(frontmostBundleID: "com.kite.app.agentcheck") == .proceed)
        #expect(focusGuard.losses == 0)
    }

    @Test(arguments: ["com.kite.app", "com.apple.Terminal", "com.kite.app.agentcheck.other", ""])
    func anyOtherAppFailsTheCheck(frontmost: String) {
        var focusGuard = FocusGuard(identity: identity)
        guard case .failCheck = focusGuard.evaluate(frontmostBundleID: frontmost) else {
            Issue.record("expected failCheck for \(frontmost)")
            return
        }
        #expect(focusGuard.losses == 1)
    }

    @Test func noFrontmostAppIsALoss() {
        var focusGuard = FocusGuard(identity: identity)
        guard case .failCheck = focusGuard.evaluate(frontmostBundleID: nil) else {
            Issue.record("expected failCheck")
            return
        }
        #expect(focusGuard.losses == 1)
    }

    @Test func thirdLossAbortsTheRunAndStaysAborted() {
        var focusGuard = FocusGuard(identity: identity)
        _ = focusGuard.evaluate(frontmostBundleID: "com.kite.app")
        #expect(focusGuard.evaluate(frontmostBundleID: identity.bundleID) == .proceed)
        _ = focusGuard.evaluate(frontmostBundleID: nil)
        guard case .abortRun = focusGuard.evaluate(frontmostBundleID: "com.apple.finder") else {
            Issue.record("expected abortRun on the third loss")
            return
        }
        #expect(focusGuard.isExhausted)
        guard case .abortRun = focusGuard.evaluate(frontmostBundleID: identity.bundleID) else {
            Issue.record("an exhausted guard must not proceed again")
            return
        }
    }

    @Test func limitIsThree() {
        #expect(Limits.maxFocusLosses == 3)
        #expect(FocusGuard(identity: identity).maxLosses == 3)
    }
}

struct FrontmostResolutionTests {
    let copy = CopyIdentity().bundleID

    @Test func agreeingReadingsAreUsed() {
        #expect(FrontmostResolution.combined(accessibility: copy, workspace: copy, copyBundleID: copy) == copy)
    }

    @Test func disagreementNeverYieldsTheCopy() {
        #expect(FrontmostResolution.combined(accessibility: copy, workspace: "com.kite.app", copyBundleID: copy)
            == "com.kite.app")
        #expect(FrontmostResolution.combined(accessibility: "com.a", workspace: copy, copyBundleID: copy) == "com.a")
    }

    @Test func oneReadingIsUsedAlone() {
        #expect(FrontmostResolution.combined(accessibility: nil, workspace: "com.a", copyBundleID: copy) == "com.a")
        #expect(FrontmostResolution.combined(accessibility: "com.b", workspace: nil, copyBundleID: copy) == "com.b")
        #expect(FrontmostResolution.combined(accessibility: nil, workspace: nil, copyBundleID: copy) == nil)
    }
}
