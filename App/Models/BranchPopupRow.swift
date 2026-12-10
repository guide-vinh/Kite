/// One row of the branch popup (git spec §2). Pure; built by `BranchPopupContent`.
struct BranchPopupRow: Sendable, Equatable, Identifiable {
    /// What the row stands for.
    enum Kind: Sendable, Equatable {
        /// A local branch.
        case branch
        /// HEAD itself, which `for-each-ref` does not list: the detached commit, or the unborn branch.
        case head
    }

    let kind: Kind
    /// The branch name, or "Detached at 1a2b3c4" / "main — No commits yet".
    let title: String
    /// The last commit's subject; empty for `.head`.
    let subject: String
    /// "2 min ago"; empty for `.head`.
    let date: String
    let isCurrent: Bool
    /// UTF-16 offsets of the query in `title`.
    let highlights: [Range<Int>]

    var id: String {
        title
    }

    /// The row spoken: the full name, whatever the row truncates.
    var accessibilityLabel: String {
        [title, subject, date].filter { !$0.isEmpty }.joined(separator: ", ")
    }
}
