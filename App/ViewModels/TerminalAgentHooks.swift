import Foundation

/// What one terminal panel's agent state needs from outside (`TerminalTabsViewModel+AgentState`, step 50 A3): the
/// app's notification centre (set by the composition root; `nil` in tests without one: no notifications, no
/// long-command attention, Kite counts as active), the clock and the stale-check timer (replaced in tests).
@MainActor
final class TerminalAgentHooks {
    var attention: TerminalAttentionCenter?
    var clock: @MainActor () -> ContinuousClock.Instant = { ContinuousClock.now }
    /// Runs `action` after `delay`.
    var schedule: @MainActor (Duration, @escaping @MainActor () -> Void) -> Void = { delay, action in
        Task {
            // A cancelled sleep only ends the wait early; nothing cancels it, and the check reads the time itself.
            try? await Task.sleep(for: delay)
            action()
        }
    }

    /// The tabs with a stale check scheduled (at most one each).
    var staleChecks: Set<UUID> = []

    var isAppActive: Bool {
        attention?.isAppActive ?? true
    }
}
