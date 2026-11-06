import CoreKit
import Foundation

/// The branch popup's search (git spec §2): a case-insensitive substring of the name, in the list's order (most recent
/// commit first, no pinning). Pure.
enum BranchPopupFilter {
    /// One branch that matched, with where the query sits in its name.
    struct Match: Sendable, Equatable {
        let branch: GitBranch
        /// UTF-16 offsets of the match (`HighlightedText`); empty for an empty query.
        let highlights: [Range<Int>]
    }

    static func matches(_ branches: [GitBranch], query: String) -> [Match] {
        guard !query.isEmpty else {
            return branches.map { Match(branch: $0, highlights: []) }
        }
        return branches.compactMap { branch in
            highlights(of: query, in: branch.name).map { Match(branch: branch, highlights: $0) }
        }
    }

    /// Where `query` first sits in `text`; `nil` when it does not. An empty query matches with nothing to highlight.
    static func highlights(of query: String, in text: String) -> [Range<Int>]? {
        guard !query.isEmpty else {
            return []
        }
        guard let range = text.range(of: query, options: [.caseInsensitive]) else {
            return nil
        }
        let start = range.lowerBound.utf16Offset(in: text)
        return [start ..< range.upperBound.utf16Offset(in: text)]
    }
}
