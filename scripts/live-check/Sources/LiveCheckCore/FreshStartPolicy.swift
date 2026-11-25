import Foundation

/// Clean start after a broken check: a check that failed (a failed fact, a timeout or a focus loss all end as `fail`)
/// leaves the copy in an unknown state, so before the next check it is quit, its preferences and saved state go, and
/// it is launched fresh. Never after the last check or when the run stops (cleanup follows anyway). If the copy was
/// frontmost, the launch takes no focus from anyone and counts no re-activation; if it was not, it uses one of the
/// run's re-activations; with none left it is launched without activating (the next check's focus regain then
/// reports it, as for any copy that is not frontmost).
public enum FreshStartPolicy {
    public static func decide(
        after outcome: CheckOutcome,
        isLastCheck: Bool,
        runStops: Bool,
        copyWasFrontmost: Bool,
        hasReactivationLeft: Bool
    ) -> FreshStartDecision {
        guard outcome.isFailure, !isLastCheck, !runStops else { return .keep }
        if copyWasFrontmost {
            return .relaunch(activates: true, usesReactivation: false)
        }
        if hasReactivationLeft {
            return .relaunch(activates: true, usesReactivation: true)
        }
        return .relaunch(activates: false, usesReactivation: false)
    }
}
