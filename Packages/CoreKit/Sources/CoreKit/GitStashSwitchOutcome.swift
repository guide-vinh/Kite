/// The result of `GitBranchManaging.stashAndSwitch(to:in:)`.
public struct GitStashSwitchOutcome: Sendable, Equatable {
    /// A stash entry was created (`false` when there was nothing to stash).
    public var didStash: Bool

    public init(didStash: Bool) {
        self.didStash = didStash
    }
}
