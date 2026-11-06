import Foundation

/// The commit success line and toast: one text in both places. `CommitSuccessFit` says how it gives way.
struct CommitSuccess: Sendable, Equatable {
    let id = UUID()
    /// The whole sentence, for the tooltip and accessibility.
    let text: String
    /// "Committed a9f3c1e": never truncated.
    let lead: String
    /// " · subject": what truncates, or drops whole.
    let tail: String
}
