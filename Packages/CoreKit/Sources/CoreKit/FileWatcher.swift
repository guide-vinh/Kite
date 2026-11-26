import Foundation

/// Watches a directory tree and reports which directories changed, debounced.
public protocol FileWatcher: Sendable {
    /// Starts watching `root` (recursively, file-level). The stream is live when this returns.
    /// Cancelling the consuming task / dropping the stream stops and releases the underlying watch.
    ///
    /// Never blocks the caller's thread: starting a watch can wait on the kernel for seconds (opening the root and its
    /// parents), so implementations do that work on their own queue and suspend the caller (ADR 2026-11-26, LC6).
    func events(for root: URL, debounce: Duration) async throws(FileSystemError) -> AsyncStream<FileChangeEvent>
}
