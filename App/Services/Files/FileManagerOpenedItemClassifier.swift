import Foundation

/// `OpenedItemClassifying` from the URLs' `isDirectory` resource value, off the main actor (`@concurrent`). A
/// directory, also a package, is a folder, as before files could be opened. A URL whose value cannot be read (missing,
/// not a file URL) counts as a file, so `FileOpenRouter` reports it.
struct FileManagerOpenedItemClassifier: OpenedItemClassifying {
    @concurrent
    func classify(_ urls: [URL]) async -> OpenedItems {
        OpenedItems.split(urls) { url in
            do {
                return try url.resourceValues(forKeys: [.isDirectoryKey]).isDirectory ?? false
            } catch {
                return false // Not readable: the file path reports it (FR-PRJ-11 acceptance 7).
            }
        }
    }
}
