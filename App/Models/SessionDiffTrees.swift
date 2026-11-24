import CoreKit

/// The two trees a session diff tab compares (FR-GIT-24): the session's baseline and the latest snapshot of now.
///
/// Two values are the same tab when their baselines match: `current` moves on with every refresh of "This session"
/// (`EditorTabsViewModel.sessionSnapshotChanged`), and the file's tab follows it instead of opening a second one.
struct SessionDiffTrees: Sendable, Hashable {
    let baseline: GitTreeID
    let current: GitTreeID

    static func == (lhs: SessionDiffTrees, rhs: SessionDiffTrees) -> Bool {
        lhs.baseline == rhs.baseline
    }

    func hash(into hasher: inout Hasher) {
        hasher.combine(baseline)
    }

    var source: GitDiffSource {
        .trees(old: baseline, new: current)
    }
}
