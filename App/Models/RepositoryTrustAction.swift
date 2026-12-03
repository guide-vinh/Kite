/// The user-started git action the trust step asks about (`RepositoryTrustGate`): it names the action in the sheet's
/// title.
enum RepositoryTrustAction: String, Sendable, Equatable, CaseIterable {
    case commit
    case stage
    case unstage
    case discard
    case switchBranch
    case stashAndSwitch
    case createBranch
    case addWorktree
    case removeWorktree
}
