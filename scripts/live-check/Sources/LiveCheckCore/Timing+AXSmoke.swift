import Foundation

/// Durations of `ax-smoke` (LC8).
public extension Timing {
    /// After a launch, how long the smoke waits for the rail through the slot host: the checks' own bound for a
    /// project opened in the copy (`projectOpenTimeout`).
    static let axSmokeRailWait: Duration = projectOpenTimeout
}
