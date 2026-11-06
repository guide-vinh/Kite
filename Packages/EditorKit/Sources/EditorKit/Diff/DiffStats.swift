import CoreKit

/// How many lines a diff adds and removes (the header's "+24 −2").
public struct DiffStats: Sendable, Equatable {
    public let added: Int
    public let removed: Int

    public init(added: Int, removed: Int) {
        self.added = added
        self.removed = removed
    }

    public init(hunks: [GitDiffHunk]) {
        var added = 0
        var removed = 0
        for line in hunks.lazy.flatMap(\.lines) {
            switch line.kind {
            case .addition: added += 1
            case .deletion: removed += 1
            case .context: break
            }
        }
        self.init(added: added, removed: removed)
    }
}
