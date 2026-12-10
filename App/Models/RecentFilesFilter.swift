import CoreKit
import FileSystemKit
import Foundation

/// The rows of Recent Files (pure): the open tabs' files in recent order (`RecentTabOrder`), or for a typed query those
/// whose project-relative path (absolute for a file outside the project) matches it fuzzily, best first, ties in
/// recent order. The matcher is Quick Open's (`FuzzyMatcher`), so the highlights read the same.
enum RecentFilesFilter {
    static func rows(files: [URL], query: String, root: URL, limit: Int) -> [QuickOpenRow] {
        let matcher = FuzzyMatcher(query: query)
        guard !matcher.isEmpty else {
            return files.prefix(limit).map { QuickOpenRow(file: $0, root: root) }
        }
        let matches = files.compactMap { match($0, matcher: matcher, root: root) }
        let ranked = matches.indices.sorted { lhs, rhs in
            let (left, right) = (matches[lhs].match.score, matches[rhs].match.score)
            return left != right ? left > right : lhs < rhs
        }
        return ranked.prefix(limit).map { QuickOpenRow(match: matches[$0].match, url: matches[$0].url) }
    }

    /// `url`'s match, carrying the file's own URL; `nil` when it does not match.
    private static func match(_ url: URL, matcher: FuzzyMatcher, root: URL) -> (match: FuzzyMatch, url: URL)? {
        let path = ProjectRelativePath.text(of: url, root: root) ?? ProjectRelativePath.absoluteText(of: url)
        let candidate = FuzzyCandidate(entry: IndexedEntry(relativePath: path, isDirectory: false))
        return matcher.match(candidate).map { ($0, url) }
    }
}
