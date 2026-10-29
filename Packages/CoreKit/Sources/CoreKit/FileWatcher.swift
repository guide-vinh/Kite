import Foundation

/// Watches a directory tree and reports which directories changed, debounced.
public protocol FileWatcher: Sendable {
    /// Starts watching `root` (recursively, file-level). The stream is live when this returns.
    /// Cancelling the consuming task / dropping the stream stops and releases the underlying watch.
    func events(for root: URL, debounce: Duration) throws(FileSystemError) -> AsyncStream<FileChangeEvent>
}
