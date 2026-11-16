import Foundation

/// RV1-P4 triage of the Git suites (branch, changes, commit, diff, branch minimum window).
/// Every finding the census of the checks after RV1-P4 still reports (reduced matrix of every suite, full
/// matrix of the Git and window suites), judged from its render.
/// `accepted`: the finding is not a defect a person sees, with the reason; `realDefect`: a defect the fix Peer
/// removes together with its entry.
extension LayoutAuditException {
    static let rv1TriageGit: [LayoutAuditException] = [
        // BranchMinimumWindowSnapshotTests
        .accepted(
            "min-*failed-message-*", .truncated, "A failure that says a great deal",
            RV1Reason.a2
        ),
    ]
}
