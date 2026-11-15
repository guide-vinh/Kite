/// When the commit button works (brief 29B round 3): a summary, no conflicted path, and something to record: a staged
/// change, an amend, or a merge to conclude (`CLIGitCommitService` allows these). Why it does not: `CommitBlocker`.
/// Pure.
enum CommitEnablement {
    static func canCommit(
        metrics: CommitMessageMetrics,
        presentation: GitStatusPresentation?,
        isAmending: Bool
    ) -> Bool {
        CommitBlocker(metrics: metrics, presentation: presentation, isAmending: isAmending) == nil
    }
}
