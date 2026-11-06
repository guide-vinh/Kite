import Foundation

/// A local branch (`refs/heads/`), as listed by `GitBranchManaging.branches(in:)`.
public struct GitBranch: Sendable, Equatable, Identifiable {
    /// Short name, `refs/heads/` stripped.
    public var name: String
    /// HEAD points at this branch.
    public var isCurrent: Bool
    /// Short upstream name (e.g. `origin/main`); `nil` when none is configured.
    public var upstream: String?
    public var lastCommitDate: Date
    /// Subject of the tip commit (display only).
    public var subject: String
    public var shortOID: String

    public var id: String {
        name
    }

    public init(
        name: String,
        isCurrent: Bool,
        upstream: String?,
        lastCommitDate: Date,
        subject: String,
        shortOID: String
    ) {
        self.name = name
        self.isCurrent = isCurrent
        self.upstream = upstream
        self.lastCommitDate = lastCommitDate
        self.subject = subject
        self.shortOID = shortOID
    }
}
