import Foundation

/// URLs from the system (`KiteAppDelegate.application(_:open:)`) split by kind: folders (also packages) open as
/// projects (`SystemFolderOpener`), everything else as single files (`FileOpenRouter`, FR-PRJ-11). Each keeps its
/// order.
struct OpenedItems: Sendable, Equatable {
    var folders: [URL] = []
    var files: [URL] = []

    var isEmpty: Bool {
        folders.isEmpty && files.isEmpty
    }

    /// `urls` split by `isDirectory`.
    static func split(_ urls: [URL], isDirectory: (URL) -> Bool) -> Self {
        var items = Self()
        for url in urls {
            if isDirectory(url) {
                items.folders.append(url)
            } else {
                items.files.append(url)
            }
        }
        return items
    }

    /// `self` followed by `other`.
    func appending(_ other: Self) -> Self {
        Self(folders: folders + other.folders, files: files + other.files)
    }
}
