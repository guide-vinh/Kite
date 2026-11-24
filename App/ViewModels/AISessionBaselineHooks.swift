import CoreKit

/// What the session baselines need from outside the terminal panel (`TerminalTabsViewModel+SessionBaseline`); set by
/// the workspace, replaced in tests.
@MainActor
final class AISessionBaselineHooks {
    /// The snapshot service once git is available. `nil` (tests and renders without a workspace): no baseline is taken.
    var snapshotter: (@MainActor () async -> (any GitSnapshotting)?)?
    /// How long the typed command waits for the snapshot.
    var holdLimit: Duration = Timing.sessionBaselineHoldLimit
}
