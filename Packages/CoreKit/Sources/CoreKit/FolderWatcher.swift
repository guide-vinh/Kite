import Foundation

/// Watches a set of folders for changes of their own entries (created, deleted, renamed; not their subfolders'), faster
/// than `FileWatcher`, whose events macOS can deliver late (ADR 2026-12-26). It covers less: folders past the
/// implementation's limit, or that cannot be opened, are left to `FileWatcher`, without an error.
public protocol FolderWatcher: Sendable {
    /// Each element of `folders` is the whole set to watch from then on, most important first; the first one is watched
    /// whatever the limit. Giving the same set again watches a folder that was deleted and created again.
    ///
    /// Returns the changed folders (the URLs given), debounced; a folder that is itself deleted or renamed is reported
    /// too. Never blocks the caller. The watch ends when `folders` ends or the consumer cancels or drops the result.
    func changes(in folders: AsyncStream<[URL]>) -> AsyncStream<Set<URL>>
}
