import Foundation

/// What the runner does between a check and the next one (`FreshStartPolicy`).
public enum FreshStartDecision: Sendable, Equatable {
    /// The check did not break: the next check starts with the copy as it is.
    case keep
    /// Quit the copy by its verified PID (force if needed), remove its preferences and saved state (the copy stays),
    /// launch it again. `activates`: the launch makes it frontmost; `usesReactivation`: that takes one of the run's
    /// re-activations (the copy was not frontmost before).
    case relaunch(activates: Bool, usesReactivation: Bool)
}
