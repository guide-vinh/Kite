import CoreKit
import Foundation

/// A `ProjectFileEnumerating` that returns fixed entries (stands for `git ls-files` in workspace tests).
struct FakeProjectEnumerator: ProjectFileEnumerating {
    let name: String
    var entries: [IndexedEntry] = []

    func entries(under _: URL, root _: URL, options _: FileIndexOptions) async throws(SearchError)
        -> [IndexedEntry]
    {
        entries
    }
}
