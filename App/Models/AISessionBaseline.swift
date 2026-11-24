import CoreKit
import Foundation

/// A terminal tab's session baseline (FR-GIT-21): the tree of its working tree when its AI session started, kept in
/// memory with the tab only. "This session" lists what differs from it.
struct AISessionBaseline: Sendable, Equatable {
    let tree: GitTreeID
    /// Untracked files left out because each was over the per-file limit (FR-GIT-22).
    let skippedLargeFiles: [GitRepositoryPath]
    /// The folder the snapshot was taken in (the tab's start folder); git finds its repository from there.
    let folder: URL
    /// The snapshot landed after the command was typed, or Kite saw an agent the user started by hand: the
    /// baseline may already hold the agent's first edits.
    let takenAfterStart: Bool
    /// When the session started (the tab opened, or the agent was first seen).
    let startedAt: ContinuousClock.Instant
    /// When the snapshot landed: the newest baseline is the session target when the selected tab has none.
    let takenAt: ContinuousClock.Instant
}
