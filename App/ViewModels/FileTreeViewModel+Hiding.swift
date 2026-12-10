import CoreKit
import Foundation

/// Why an item that is on disk has no row, for the notice after a drop (FR-TREE-26).
extension FileTreeViewModel {
    /// The row of `url`, whatever the Unicode form or trailing slash of its path.
    func row(at url: URL) -> FileTreeRow? {
        let key = DirectoryKey(url)
        return rows.first { DirectoryKey($0.node.url) == key }
    }

    /// The options that keep `urls`, which are on disk but have no row, out of the tree; empty when neither can. An
    /// item
    /// git does not ignore can only be a hidden file (a dotfile, or one with the hidden flag), so nothing is read here.
    func hidingRules(of urls: [URL]) async -> Set<TreeHidingRule> {
        guard !urls.isEmpty else { return [] }
        var ignored: Set<URL> = []
        if respectGitignore, let repository {
            do {
                ignored = try await repository.ignoreChecker.ignoredPaths(urls, repositoryRoot: repository.root)
            } catch {
                logger.error("Ignore check failed after a drop") // The listing's own check failed too and said so.
            }
        }
        var rules: Set<TreeHidingRule> = ignored.isEmpty ? [] : [.gitignore]
        if !showHiddenFiles, urls.contains(where: { $0.lastPathComponent.hasPrefix(".") || !ignored.contains($0) }) {
            rules.insert(.hiddenFiles)
        }
        return rules
    }
}
