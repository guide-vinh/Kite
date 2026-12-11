import LiveCheckCore
import Testing

/// HARNESSSTUCK: a focus loss on the GitHub-hosted runner costs at most its row; on a person's Mac nothing changes and
/// the copy is never activated after a loss (TESTFOCUS): the hosted path needs a `HostedRunner`, and only
/// `HostedRunner.detect` with the runner, Actions and the flag all set makes one.
struct HostedFocusRecoveryTests {
    let copy = CopyIdentity().bundleID
    let finder = "com.apple.finder"
    static let hosted = [
        "RUNNER_ENVIRONMENT": "github-hosted", "GITHUB_ACTIONS": "true", HostedRunner.flagVariable: "1",
    ]

    @Test func theHostedRunnerNeedsAllThreeVariables() {
        #expect(HostedRunner.detect(environment: Self.hosted) != nil)
        for name in Self.hosted.keys {
            var partial = Self.hosted
            partial[name] = nil
            #expect(HostedRunner.detect(environment: partial) == nil, "detected without \(name)")
        }
    }

    @Test func aPersonsMacIsNeverHosted() {
        #expect(HostedRunner.detect(environment: [:]) == nil)
        // The flag exported by mistake in a person's shell: still no hosted runner.
        #expect(HostedRunner.detect(environment: [HostedRunner.flagVariable: "1"]) == nil)
        // A self-hosted runner, or the flag off.
        var selfHosted = Self.hosted
        selfHosted["RUNNER_ENVIRONMENT"] = "self-hosted"
        #expect(HostedRunner.detect(environment: selfHosted) == nil)
        var flagOff = Self.hosted
        flagOff[HostedRunner.flagVariable] = "0"
        #expect(HostedRunner.detect(environment: flagOff) == nil)
    }

    @Test func withoutTheRunnerNothingChanges() {
        let policy = FocusRecoveryPolicy(hosted: nil)
        #expect(!policy.reactivatesAfterLoss)
        #expect(policy.maxResumes == Limits.maxCheckResumes)
        #expect(policy.maxFocusLosses == Limits.maxFocusLosses)
        #expect(policy.waitPolicy == FocusWaitPolicy())
    }

    @Test func onTheRunnerALossReactivatesAndRetriesTheRowOnce() {
        let policy = FocusRecoveryPolicy(hosted: HostedRunner.detect(environment: Self.hosted))
        #expect(policy.reactivatesAfterLoss)
        #expect(policy.maxResumes == 1)
        #expect(CheckInterruption.mayResume(after: 0, limit: policy.maxResumes))
        #expect(!CheckInterruption.mayResume(after: 1, limit: policy.maxResumes))
        #expect(policy.afterReactivation(frontmostBundleID: copy, copyBundleID: copy) == .retry)
    }

    @Test func aCopyStillBehindIsNotRunWithTheReason() {
        let policy = FocusRecoveryPolicy(hosted: HostedRunner.detect(environment: Self.hosted))
        guard case let .notRun(reason) = policy.afterReactivation(frontmostBundleID: finder, copyBundleID: copy) else {
            Issue.record("a copy behind Finder was retried")
            return
        }
        #expect(reason.hasPrefix(FocusRegainPolicy.notFrontmostReason))
        #expect(reason.contains(finder))
        #expect(reason.contains("the next rows go on"))
    }

    @Test func onTheRunnerLossesNeverAbortTheRun() {
        let policy = FocusRecoveryPolicy(hosted: HostedRunner.detect(environment: Self.hosted))
        var focusGuard = FocusGuard(identity: CopyIdentity(), maxLosses: policy.maxFocusLosses)
        for _ in 0 ..< Limits.maxFocusLosses * 10 {
            if case .abortRun = focusGuard.evaluate(frontmostBundleID: finder) {
                Issue.record("a hosted focus loss aborted the run")
            }
        }
        #expect(!focusGuard.isExhausted)
        #expect(focusGuard.evaluate(frontmostBundleID: copy) == .proceed)
    }

    /// The stuck row of run 48604551940 waited the whole part limit (600 s): the hosted wait ends long before it.
    @Test func theHostedWaitIsShortAndAGiveUpIsNotRun() {
        let wait = FocusRecoveryPolicy(hosted: HostedRunner.detect(environment: Self.hosted)).waitPolicy
        #expect(wait.limit == Timing.hostedFocusWaitLimit)
        #expect(wait.limit * 10 < Timing.focusWaitLimit)
        let decision = wait.decide(
            frontmostBundleID: finder, copyBundleID: copy, sessionUsable: true, elapsed: Timing.hostedFocusWaitLimit
        )
        #expect(decision == .giveUp(wait.giveUpReason(frontmostBundleID: finder)))
    }
}
