import Foundation

/// Project icon durations (ADR 2026-11-30 project-rail-shows-the-project-icon).
extension Timing {
    /// Quiet time after the last file event near a project's icon places before the icon is looked up again: a build
    /// or a checkout touching many folders costs one lookup, and a changed icon still shows within a couple of seconds.
    static let projectIconRefreshDebounce: Duration = .seconds(1)
}
