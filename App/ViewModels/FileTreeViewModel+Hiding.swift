import CoreKit
import Foundation

/// Why an item that is on disk has no row, for the notice after a drop (FR-TREE-26).
extension FileTreeViewModel {
    /// The row of `url`, whatever the Unicode form or trailing slash of its path.
    func row(at url: URL) -> FileTreeRow? {
        let key = DirectoryKey(url)
        return rows.first { DirectoryKey($0.node.url) == key }
    }

    /// The options that keep `urls` out of the tree; empty when neither does.
    func hidingRules(of urls: [URL]) async -> Set<TreeHidingRule> {
        guard !urls.isEmpty else { return [] }
        var rules: Set<TreeHidingRule> = []
        if !showHiddenFiles, urls.contains(where: isHiddenFile) {
            rules.insert(.hiddenFiles)
        }
        if respectGitignore, let repository {
            do {
                let ignored = try await repository.ignoreChecker.ignoredPaths(urls, repositoryRoot: repository.root)
                if !ignored.isEmpty {
                    rules.insert(.gitignore)
                }
            } catch {
                return rules // The listing's own check failed too then: it showed the folder unfiltered and said so.
            }
        }
        return rules
    }

    private func isHiddenFile(_ url: URL) -> Bool {
        if url.lastPathComponent.hasPrefix(".") {
            return true
        }
        do {
            return try url.resourceValues(forKeys: [.isHiddenKey]).isHidden == true
        } catch {
            return false // Gone already: nothing to explain.
        }
    }
}
