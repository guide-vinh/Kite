import CoreKit

/// What a Welcome recents row shows trailing (Floating Glass spec §2 "Recents row": branch 10.5, round 3 item 5), from
/// one `GitService.status(at:)` read. Decided labels:
/// - on a branch: its name;
/// - a branch with no commits yet: its name (HEAD already names it; "No commits yet" would not fit the 10.5 pt line);
/// - detached HEAD: the short commit id (as the sidebar's "Detached at …", without the words);
/// - not a repository, no branch headers, or a failed read: no line (`nil`).
/// Pure (`RecentBranchTests`).
struct RecentBranch: Sendable, Equatable {
    let label: String

    init(label: String) {
        self.label = label
    }

    /// The line for a status read, or `nil` when the row shows none.
    init?(_ result: Result<GitRepositoryStatus, GitError>) {
        guard case let .success(status) = result else {
            return nil
        }
        switch GitHeadDisplay(head: status.status.branch?.head) {
        case let .branch(name), let .unborn(name):
            self.init(label: name)
        case let .detached(shortID):
            self.init(label: shortID)
        case .unknown:
            return nil
        }
    }
}
