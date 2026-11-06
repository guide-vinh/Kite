/// When the commit button works (brief 29B round 3): a summary, no conflicted path, and something to record: a staged
/// change, an amend, or a merge to conclude (`CLIGitCommitService` allows these). Pure.
enum CommitEnablement {
    static func canCommit(
        metrics: CommitMessageMetrics,
        presentation: GitStatusPresentation?,
        isAmending: Bool
    ) -> Bool {
        guard let presentation, !metrics.isSummaryEmpty, presentation.rows(in: .conflicted).isEmpty else {
            return false
        }
        return !presentation.rows(in: .staged).isEmpty || isAmending || presentation.operation == .merging
    }
}
