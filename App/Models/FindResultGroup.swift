import CoreKit
import Foundation

/// The Find in Files matches of one file, as the sidebar lists them under a file header. Pure.
struct FindResultGroup: Identifiable, Equatable, Sendable {
    private static let separator: Character = "/"

    /// Path relative to the project root; also the group's identity.
    let relativePath: String
    let url: URL
    /// The matching lines, ascending.
    let matches: [ContentSearchMatch]
    /// The searcher stopped reading this file at its per-file cap ("first N matches in this file").
    let isCapped: Bool

    var id: String {
        relativePath
    }

    /// The file name (last path component).
    var name: String {
        relativePath.split(separator: Self.separator).last.map(String.init) ?? relativePath
    }

    /// The containing folder relative to the root; empty for a file at the root.
    var folder: String {
        (relativePath as NSString).deletingLastPathComponent
    }

    /// Groups `result.matches` by file, keeping the searcher's order (it reports each file's lines together; a file
    /// that appears again later is still merged into its first group).
    static func groups(from result: ContentSearchResult, root: URL) -> [FindResultGroup] {
        var order: [String] = []
        var matchesByPath: [String: [ContentSearchMatch]] = [:]
        for match in result.matches {
            if matchesByPath[match.relativePath] == nil {
                order.append(match.relativePath)
            }
            matchesByPath[match.relativePath, default: []].append(match)
        }
        return order.map { path in
            FindResultGroup(
                relativePath: path,
                url: root.appending(path: path, directoryHint: .notDirectory),
                matches: matchesByPath[path] ?? [],
                isCapped: result.cappedFiles.contains(path)
            )
        }
    }
}
