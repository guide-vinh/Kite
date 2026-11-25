import LiveCheckCore
import Testing

/// Brief LC1-p6 item 5: the clean start after a broken check, and its share of the focus takes.
struct FreshStartTests {
    func decide(
        _ outcome: CheckOutcome,
        last: Bool = false,
        stops: Bool = false,
        frontmost: Bool = true,
        left: Bool = true
    ) -> FreshStartDecision {
        FreshStartPolicy.decide(
            after: outcome, isLastCheck: last, runStops: stops, copyWasFrontmost: frontmost, hasReactivationLeft: left
        )
    }

    @Test func onlyAFailedCheckBreaksTheCopy() {
        #expect(decide(.pass("ok")) == .keep)
        #expect(decide(.needsPerson("drawing")) == .keep)
        #expect(decide(.notRun("copy not frontmost")) == .keep)
        #expect(decide(.fail("timed out after 300 s")) == .relaunch(activates: true, usesReactivation: false))
        #expect(decide(.fail("focus lost: frontmost is com.example.editor")) != .keep)
    }

    @Test func neverAfterTheLastCheckOrWhenTheRunStops() {
        #expect(decide(.fail("x"), last: true) == .keep)
        #expect(decide(.fail("x"), stops: true) == .keep)
    }

    @Test func notFrontmostUsesAReactivationOrDoesNotActivate() {
        #expect(decide(.fail("focus lost"), frontmost: false) == .relaunch(activates: true, usesReactivation: true))
        #expect(decide(.fail("focus lost"), frontmost: false, left: false)
            == .relaunch(activates: false, usesReactivation: false))
        #expect(decide(.fail("x"), frontmost: true, left: false) == .relaunch(activates: true, usesReactivation: false))
    }

    @Test func aRelaunchReactivationSharesTheRunsTwo() {
        var policy = FocusRegainPolicy()
        var focusGuard = FocusGuard(identity: CopyIdentity())
        let first = policy.useReactivation()
        #expect(first)
        #expect(policy.beforeCheck(frontmostBundleID: "com.example.editor", focusGuard: &focusGuard)
            == .reactivate(attempt: 2, limit: 2))
        let third = policy.useReactivation()
        #expect(!third)
        #expect(policy.reactivations == 2)
        #expect(!policy.hasReactivationLeft)
    }
}
