import LiveCheckCore
import Testing

struct FocusRegainPolicyTests {
    let copy = CopyIdentity().bundleID
    let other = "com.example.editor"

    @Test func frontmostCopyProceedsWithoutReactivationOrLoss() {
        var policy = FocusRegainPolicy()
        var focusGuard = FocusGuard(identity: CopyIdentity())
        #expect(policy.beforeCheck(frontmostBundleID: copy, focusGuard: &focusGuard) == .proceed)
        #expect(policy.reactivations == 0)
        #expect(focusGuard.losses == 0)
    }

    @Test func successfulReactivationCountsNoLoss() {
        var policy = FocusRegainPolicy()
        var focusGuard = FocusGuard(identity: CopyIdentity())
        #expect(policy.beforeCheck(frontmostBundleID: other, focusGuard: &focusGuard)
            == .reactivate(attempt: 1, limit: 2))
        #expect(policy.afterReactivation(frontmostBundleID: copy, focusGuard: &focusGuard) == .proceed)
        #expect(focusGuard.losses == 0)
    }

    @Test func failedReactivationIsNotRunAndALoss() {
        var policy = FocusRegainPolicy()
        var focusGuard = FocusGuard(identity: CopyIdentity())
        _ = policy.beforeCheck(frontmostBundleID: other, focusGuard: &focusGuard)
        #expect(policy.afterReactivation(frontmostBundleID: other, focusGuard: &focusGuard)
            == .notRun("copy not frontmost"))
        #expect(focusGuard.losses == 1)
    }

    @Test func noFrontmostAppAfterReactivationIsALoss() {
        var policy = FocusRegainPolicy()
        var focusGuard = FocusGuard(identity: CopyIdentity())
        _ = policy.beforeCheck(frontmostBundleID: nil, focusGuard: &focusGuard)
        #expect(policy.afterReactivation(frontmostBundleID: nil, focusGuard: &focusGuard)
            == .notRun(FocusRegainPolicy.notFrontmostReason))
        #expect(focusGuard.losses == 1)
    }

    @Test func atMostTwoReactivationsPerRun() {
        var policy = FocusRegainPolicy()
        var focusGuard = FocusGuard(identity: CopyIdentity())
        #expect(policy.beforeCheck(frontmostBundleID: other, focusGuard: &focusGuard)
            == .reactivate(attempt: 1, limit: 2))
        #expect(policy.afterReactivation(frontmostBundleID: copy, focusGuard: &focusGuard) == .proceed)
        #expect(policy.beforeCheck(frontmostBundleID: other, focusGuard: &focusGuard)
            == .reactivate(attempt: 2, limit: 2))
        #expect(policy.afterReactivation(frontmostBundleID: copy, focusGuard: &focusGuard) == .proceed)
        #expect(!policy.hasReactivationLeft)
        #expect(policy.beforeCheck(frontmostBundleID: other, focusGuard: &focusGuard) == .notRun("copy not frontmost"))
        #expect(policy.reactivations == 2)
        #expect(focusGuard.losses == 1)
        #expect(Limits.maxReactivations == 2)
    }

    @Test func thirdLossThroughRegainAbortsTheRun() {
        var policy = FocusRegainPolicy()
        var focusGuard = FocusGuard(identity: CopyIdentity())
        _ = focusGuard.evaluate(frontmostBundleID: other) // loss 1 inside a check
        _ = focusGuard.evaluate(frontmostBundleID: other) // loss 2 inside a check
        #expect(policy.beforeCheck(frontmostBundleID: other, focusGuard: &focusGuard)
            == .reactivate(attempt: 1, limit: 2))
        guard case .abortRun = policy.afterReactivation(frontmostBundleID: other, focusGuard: &focusGuard) else {
            Issue.record("the third loss must abort the run")
            return
        }
        #expect(focusGuard.isExhausted)
    }

    @Test func exhaustedGuardAbortsWithoutReactivating() {
        var policy = FocusRegainPolicy()
        var focusGuard = FocusGuard(identity: CopyIdentity())
        for _ in 0 ..< Limits.maxFocusLosses {
            _ = focusGuard.evaluate(frontmostBundleID: other)
        }
        guard case .abortRun = policy.beforeCheck(frontmostBundleID: copy, focusGuard: &focusGuard) else {
            Issue.record("an exhausted guard must abort, even with the copy frontmost")
            return
        }
        #expect(policy.reactivations == 0)
    }

    /// Launch (1 focus take) + at most 2 re-activations: never more than 3 focus takes, whatever the sequence.
    @Test func focusTakesStayWithinThree() {
        var policy = FocusRegainPolicy()
        var focusGuard = FocusGuard(identity: CopyIdentity())
        var takes = 1
        for _ in 0 ..< 10 {
            switch policy.beforeCheck(frontmostBundleID: other, focusGuard: &focusGuard) {
            case .reactivate:
                takes += 1
                _ = policy.afterReactivation(frontmostBundleID: other, focusGuard: &focusGuard)
            case .abortRun:
                break
            case .proceed, .notRun:
                continue
            }
        }
        #expect(takes <= 3)
        #expect(focusGuard.isExhausted)
    }

    @Test func recordLossCountsAndAbortsOnTheThird() {
        var focusGuard = FocusGuard(identity: CopyIdentity())
        #expect(focusGuard.recordLoss(frontmostBundleID: copy) != .proceed)
        _ = focusGuard.recordLoss(frontmostBundleID: nil)
        guard case .abortRun = focusGuard.recordLoss(frontmostBundleID: other) else {
            Issue.record("expected abortRun")
            return
        }
        #expect(focusGuard.losses == 3)
    }
}
