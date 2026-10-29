import CoreKit

/// Accumulates `# branch.*` headers and turns them into a `GitBranchInfo`.
struct BranchHeaders: Equatable {
    var oid: String?
    var head: String?
    var upstream: String?
    var aheadBehind: GitAheadBehind?

    /// Applies one header entry (without the leading `# `). Unknown headers are ignored.
    mutating func apply(_ header: String) throws(GitError) {
        let parts = header.split(separator: " ", maxSplits: 1, omittingEmptySubsequences: false)
        let key = parts.first.map(String.init) ?? ""
        let value = parts.count > 1 ? String(parts[1]) : nil
        switch key {
        case PorcelainV2.branchOidKey: oid = try Self.required(value)
        case PorcelainV2.branchHeadKey: head = try Self.required(value)
        case PorcelainV2.branchUpstreamKey: upstream = try Self.required(value)
        case PorcelainV2.branchAheadBehindKey: aheadBehind = try AheadBehindParser.parse(Self.required(value))
        default: break
        }
    }

    /// `nil` when no branch headers were seen; throws when they are incomplete or contradictory.
    func branchInfo() throws(GitError) -> GitBranchInfo? {
        guard let oid, let head else {
            if oid == nil, head == nil, upstream == nil, aheadBehind == nil {
                return nil
            }
            throw .parseFailed(detail: "incomplete branch headers")
        }
        return try GitBranchInfo(head: Self.gitHead(oid: oid, head: head), upstream: upstream, aheadBehind: aheadBehind)
    }

    private static func gitHead(oid: String, head: String) throws(GitError) -> GitHead {
        switch (oid == PorcelainV2.initialOid, head == PorcelainV2.detachedHead) {
        case (true, true): throw .parseFailed(detail: "detached head without commits")
        case (true, false): .unborn(name: head)
        case (false, true): .detached(oid: oid)
        case (false, false): .branch(name: head, oid: oid)
        }
    }

    private static func required(_ value: String?) throws(GitError) -> String {
        guard let value, !value.isEmpty else {
            throw .parseFailed(detail: "branch header without value")
        }
        return value
    }
}
