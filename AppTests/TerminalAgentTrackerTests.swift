import CoreKit
import Foundation
@testable import Kite
import Testing

/// Step 50 A3: the per-tab agent state machine on a fake clock (instants passed in; nothing sleeps).
struct TerminalAgentTrackerTests {
    private let start = ContinuousClock.now
    private let stale = Duration.seconds(30)

    @Test func eachProgressStateMapsToWorkingOrIdle() {
        var tracker = TerminalAgentTracker(staleInterval: stale)
        #expect(tracker.state == .idle)
        tracker.receive(.set(percent: 40), now: start)
        #expect(tracker.state == .working(progress: 40))
        tracker.receive(.error(percent: nil), now: start)
        #expect(tracker.state == .working(progress: 40), "error without a value keeps the percentage")
        tracker.receive(.warning(percent: 70), now: start)
        #expect(tracker.state == .working(progress: 70))
        tracker.receive(.indeterminate, now: start)
        #expect(tracker.state == .working(progress: nil))
        tracker.receive(.remove, now: start)
        #expect(tracker.state == .idle)
    }

    @Test func outputNeverStartsWorking() {
        var tracker = TerminalAgentTracker(staleInterval: stale)
        tracker.noteOutput(now: start)
        #expect(tracker.state == .idle)
        #expect(tracker.staleDeadline == nil)
    }

    @Test func workingGoesStaleWithoutOutputAndOutputKeepsItAlive() {
        var tracker = TerminalAgentTracker(staleInterval: stale)
        tracker.receive(.indeterminate, now: start)
        #expect(tracker.staleDeadline == start + stale)
        tracker.noteOutput(now: start + .seconds(20))
        let expiredEarly = tracker.expire(now: start + .seconds(31))
        #expect(!expiredEarly, "output at 20 s moved the deadline to 50 s")
        #expect(tracker.state == .working(progress: nil))
        let expired = tracker.expire(now: start + .seconds(50))
        #expect(expired)
        #expect(tracker.state == .idle)
    }

    @Test func needsAttentionWinsAndWorkingShowsAgainOnceItClears() {
        var tracker = TerminalAgentTracker(staleInterval: stale)
        tracker.receive(.set(percent: 10), now: start)
        tracker.raiseAttention()
        #expect(tracker.state == .needsAttention)
        tracker.clearAttention()
        #expect(tracker.state == .working(progress: 10))
    }

    @Test func theAgentsEndClearsWorkingButNotAttention() {
        var tracker = TerminalAgentTracker(staleInterval: stale)
        tracker.receive(.indeterminate, now: start)
        tracker.raiseAttention()
        tracker.agentEnded()
        #expect(tracker.state == .needsAttention)
        tracker.clearAttention()
        #expect(tracker.state == .idle)
    }
}
