/// What the discard card asks about: the rows of a selection that can be discarded, tracked and untracked apart.
struct GitDiscardRequest: Sendable, Equatable {
    let tracked: [GitChangeRow]
    let untracked: [GitChangeRow]
    /// Known for one tracked file once its diff has loaded.
    var counts: GitDiscardCounts?

    /// `nil` when no row can be discarded: ⌫ on such a selection does nothing (staged, conflicted, submodule rows).
    init?(rows: [GitChangeRow]) {
        let discardable = rows.filter { $0.actions.contains(.discard) }
        guard !discardable.isEmpty else {
            return nil
        }
        tracked = discardable.filter { $0.section != .untracked }
        untracked = discardable.filter { $0.section == .untracked }
    }

    var rows: [GitChangeRow] {
        tracked + untracked
    }

    /// The one tracked file whose line counts the card states; `nil` for any other selection.
    var countedRow: GitChangeRow? {
        tracked.count == 1 && untracked.isEmpty ? tracked.first : nil
    }

    /// The operation the card's destructive button runs.
    var operation: GitChangesOperation {
        .discard(tracked: tracked.map(\.repositoryPath), untracked: untracked.map(\.repositoryPath))
    }
}
