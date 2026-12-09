import Foundation

/// The git part of a rail tile, read from the project's git panel state (no extra git calls): where HEAD is (a branch,
/// detached, no commits yet; the view words it in its `\.locale` with `GitHeadDisplay.title`, as the terminal strip
/// does: "main", "Detached at 1a2b3c4", "main — No commits yet") and the number of changed files; plus whether one of
/// its terminal tabs carries a bell mark (brief 42c: a project in the background of a window).
struct ProjectRailSnapshot: Sendable, Equatable {
    /// `nil`: not a repository, or no status yet.
    let head: GitHeadDisplay?
    let changedFileCount: Int
    let hasBellMark: Bool
    /// One of the project's terminal tabs needs the user (`TerminalTab.agentState`, step 50 A3).
    let needsAttention: Bool

    init(head: GitHeadDisplay?, changedFileCount: Int, hasBellMark: Bool = false, needsAttention: Bool = false) {
        self.head = head
        self.changedFileCount = changedFileCount
        self.hasBellMark = hasBellMark
        self.needsAttention = needsAttention
    }

    /// On the branch `branch` (`nil`: not a repository).
    init(branch: String?, changedFileCount: Int, hasBellMark: Bool = false, needsAttention: Bool = false) {
        self.init(
            head: branch.map { .branch(name: $0) }, changedFileCount: changedFileCount, hasBellMark: hasBellMark,
            needsAttention: needsAttention
        )
    }

    init(gitState: GitPanelState, hasBellMark: Bool = false, needsAttention: Bool = false) {
        self.hasBellMark = hasBellMark
        self.needsAttention = needsAttention
        guard case let .ready(presentation) = gitState else {
            head = nil
            changedFileCount = 0
            return
        }
        head = presentation.head == .unknown ? nil : presentation.head
        changedFileCount = presentation.changedFileCount
    }
}
