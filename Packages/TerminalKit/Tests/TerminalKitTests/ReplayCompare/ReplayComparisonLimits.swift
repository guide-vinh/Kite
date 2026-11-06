/// Limits of the replay comparison report (brief T16 B2).
enum ReplayComparisonLimits {
    /// Differences listed per checkpoint and category before the `+N more` line.
    static let listedPerCategory = 20
    /// Replies per side up to which the reply lists are aligned (an LCS table of this size squared); above it they
    /// are compared index by index.
    static let maxAlignedReplies = 2000
}
