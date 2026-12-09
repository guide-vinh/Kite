/// The popup's create row for the typed name (git spec §2). It stays when the name cannot be created, disabled, with
/// the reason under it. Pure; built by `BranchPopupContent`.
struct BranchCreateRow: Sendable, Equatable {
    let name: String
    /// The branch or commit it starts from.
    let source: String
    /// Why the name cannot be created; `nil` when it can.
    let problem: BranchNameProblem?
    /// A merge or rebase blocks creating and switching.
    let isBlocked: Bool

    var isEnabled: Bool {
        problem == nil && !isBlocked
    }
}
