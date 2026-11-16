import Foundation

/// The git part of a rail tile, read from the project's git panel state (no extra git calls): the HEAD text the
/// terminal strip shows ("main", "Detached at 1a2b3c4", "main — No commits yet") and the number of changed files;
/// plus whether one of its terminal tabs carries a bell mark (brief 42c: a project in the background of a window).
struct ProjectRailSnapshot: Sendable, Equatable {
    /// `nil`: not a repository, or no status yet.
    let branch: String?
    let changedFileCount: Int
    let hasBellMark: Bool
    /// One of the project's terminal tabs needs the user (`TerminalTab.agentState`, step 50 A3).
    let needsAttention: Bool

    init(branch: String?, changedFileCount: Int, hasBellMark: Bool = false, needsAttention: Bool = false) {
        self.branch = branch
        self.changedFileCount = changedFileCount
        self.hasBellMark = hasBellMark
        self.needsAttention = needsAttention
    }

    /// `bundle` selects the string table (a language's `.lproj` in tests).
    init(
        gitState: GitPanelState, hasBellMark: Bool = false, needsAttention: Bool = false, bundle: Bundle = .main,
        locale: Locale = .current
    ) {
        self.hasBellMark = hasBellMark
        self.needsAttention = needsAttention
        branch = BranchAccessory(state: gitState, bundle: bundle, locale: locale)?.head
        guard case let .ready(presentation) = gitState else {
            changedFileCount = 0
            return
        }
        changedFileCount = presentation.changedFileCount
    }
}
