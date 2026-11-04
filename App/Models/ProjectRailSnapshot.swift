import Foundation

/// The git part of a rail tile, read from the project's git panel state (no extra git calls): the HEAD text the
/// terminal strip shows ("main", "Detached at 1a2b3c4", "main — No commits yet") and the number of changed files.
struct ProjectRailSnapshot: Sendable, Equatable {
    /// `nil`: not a repository, or no status yet.
    let branch: String?
    let changedFileCount: Int

    init(branch: String?, changedFileCount: Int) {
        self.branch = branch
        self.changedFileCount = changedFileCount
    }

    /// `bundle` selects the string table (a language's `.lproj` in tests).
    init(gitState: GitPanelState, bundle: Bundle = .main, locale: Locale = .current) {
        branch = BranchAccessory(state: gitState, bundle: bundle, locale: locale)?.head
        guard case let .ready(presentation) = gitState else {
            changedFileCount = 0
            return
        }
        changedFileCount = presentation.changedFileCount
    }
}
