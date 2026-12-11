import Foundation

/// The folder hint after an editor tab's name when another tab in the window has the same name (as in VS Code): the
/// tab's parent folder, or as many of its enclosing folders as it takes to tell it from every other file of that name
/// ("src" / "lib"; "a/src" / "b/src" for nested equal parents). Tabs of one file (a file and its diff) count once; a
/// name shown by one file only gets no hint. Pure.
enum EditorTabFolderHint {
    /// The hint of each of `urls` whose name repeats, keyed by the URLs as given.
    static func hints(for urls: [URL]) -> [URL: String] {
        let files = Array(Set(urls.map(\.standardizedFileURL)))
        var byFile: [URL: String] = [:]
        for group in Dictionary(grouping: files, by: \.lastPathComponent).values where group.count > 1 {
            let parents = group.map(parentFolders)
            for (index, file) in group.enumerated() {
                let others = parents.indices.filter { $0 != index }.map { parents[$0] }
                if let hint = hint(parents[index], others: others) {
                    byFile[file] = hint
                }
            }
        }
        var result: [URL: String] = [:]
        for url in urls {
            result[url] = byFile[url.standardizedFileURL]
        }
        return result
    }

    /// The folders enclosing `url`, innermost first.
    static func parentFolders(of url: URL) -> [String] {
        url.deletingLastPathComponent().pathComponents.filter { $0 != "/" }.reversed()
    }

    /// The fewest innermost folders of `own` that no other file's folders end with, outermost first, joined by "/";
    /// all of them when no shorter run tells them apart. `nil` for a file at the volume root.
    static func hint(_ own: [String], others: [[String]]) -> String? {
        guard !own.isEmpty else {
            return nil
        }
        var count = 1
        while count < own.count, others.contains(where: { $0.prefix(count).elementsEqual(own.prefix(count)) }) {
            count += 1
        }
        return own.prefix(count).reversed().joined(separator: "/")
    }
}
