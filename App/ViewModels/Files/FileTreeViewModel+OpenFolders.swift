import CoreKit
import Foundation

/// The direct watch of the root and the open folders (DIRECTWATCH): a new, deleted or renamed item shows at once, also
/// while macOS delivers the project's file events late and while a large event is being applied. Only the tree uses it.
extension FileTreeViewModel {
    /// Keeps `watcher` on the open folders and lists each changed one again, until cancelled or the watch ends.
    func watchOpenFolders(with watcher: any FolderWatcher) async {
        let (folders, feed) = AsyncStream.makeStream(of: [URL].self, bufferingPolicy: .bufferingNewest(1))
        openFolderWatch.feed = feed
        defer {
            feed.finish()
            openFolderWatch.feed = nil
        }
        publishOpenFolders()
        await withDiscardingTaskGroup { group in
            for await changed in watcher.changes(in: folders) {
                publishOpenFolders() // Before the listing: a folder created again at the same path is watched again.
                for key in changed.map({ DirectoryKey($0) }) where openFolderWatch.begin(key) {
                    group.addTask { await self.refreshDirectly(key) }
                }
            }
        }
    }

    /// Tells the watch the root and the folders whose rows are visible: the shallow ones first, so a folder over the
    /// limit is a deep one and the folder above a watched one is watched too.
    func publishOpenFolders() {
        guard let feed = openFolderWatch.feed else { return }
        let open = expanded.filter(isShown).map { (url: $0.url, depth: $0.url.pathComponents.count, path: $0.path) }
        let sorted = open.sorted { ($0.depth, $0.path) < ($1.depth, $1.path) }
        feed.yield([rootKey.url] + sorted.map(\.url))
    }

    /// Lists `folder` again if it is loaded (e.g. after an item in it was moved to the Trash).
    func refresh(_ folder: URL) async {
        guard let loadedURL = loaded[DirectoryKey(folder)]?.url else { return }
        await reload([loadedURL])
    }

    private func refreshDirectly(_ key: DirectoryKey) async {
        repeat {
            if let url = loaded[key]?.url ?? inFlight[key] {
                await reload([url])
            }
        } while openFolderWatch.continues(key)
    }

    /// Whether every folder between the root and `key` is expanded.
    private func isShown(_ key: DirectoryKey) -> Bool {
        var parent = key.parent
        while parent != rootKey {
            guard parent.isDescendant(of: rootKey), expanded.contains(parent) else { return false }
            parent = parent.parent
        }
        return true
    }
}
