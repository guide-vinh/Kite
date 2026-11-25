import Foundation

/// Send to Coordinator…'s wait for the coordinator (G9): after Window → Coordinator's path opened or focused the hub
/// tab, the pointer line is typed once Claude Code runs there. Tries `attempt` at once, then every `poll` until it
/// succeeds or `limit` has passed (`HubHandoffPointerWaitTests`).
struct HubHandoffPointerWait: Sendable {
    var limit: Duration = Timing.hubHandoffAgentWait
    var poll: Duration = Timing.hubHandoffAgentPoll

    /// Whether `attempt` typed the line in time. Cancelling the task stops the wait (`false`).
    @MainActor
    func type(_ attempt: @MainActor () async -> Bool) async -> Bool {
        let clock = ContinuousClock()
        let deadline = clock.now + limit
        while true {
            if await attempt() {
                return true
            }
            guard clock.now < deadline else {
                return false
            }
            do {
                try await Task.sleep(for: poll)
            } catch {
                return false // Cancelled: the app or the test is ending; nothing more is typed.
            }
        }
    }
}
