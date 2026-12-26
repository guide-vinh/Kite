import Foundation

/// The file tree's side of the direct watch of its open folders: where their set goes, and which folders are being
/// listed again because of it. Such a folder has one listing at a time: a change that comes meanwhile lists it once
/// more afterwards. A newer listing would throw the running one's result away, and with changes arriving faster than a
/// listing takes the tree would never show any.
struct OpenFolderWatch {
    /// Takes the open folders; `nil` while nothing watches them.
    var feed: AsyncStream<[URL]>.Continuation?
    private var running: Set<DirectoryKey> = []
    private var changedAgain: Set<DirectoryKey> = []

    /// Whether the caller is to list `folder` now; when it is already being listed, that is repeated instead.
    mutating func begin(_ folder: DirectoryKey) -> Bool {
        guard !repeatIfRunning(folder) else { return false }
        running.insert(folder)
        return true
    }

    /// Whether a direct refresh of `folder` is running; it then lists the folder once more.
    mutating func repeatIfRunning(_ folder: DirectoryKey) -> Bool {
        guard running.contains(folder) else { return false }
        changedAgain.insert(folder)
        return true
    }

    /// A listing of `folder` ended: whether it is to be listed once more.
    mutating func continues(_ folder: DirectoryKey) -> Bool {
        if changedAgain.remove(folder) != nil {
            return true
        }
        running.remove(folder)
        return false
    }
}
