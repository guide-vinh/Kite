import Foundation

/// Where the Chat composer writes pasted images before it sends their paths to Claude Code (CHATIMAGE): a folder of
/// the app's own under the user's temp folder. Files are removed once older than `Timing.chatImageRetention`, at
/// launch and at each later save. The bytes are never logged.
protocol ChatImageStoring: Sendable {
    /// Writes `data` to a new file and returns its URL.
    func save(_ data: Data, format: ChatImageFormat) async throws -> URL
    /// Removes the files older than the retention; failures are logged, not thrown.
    func removeExpired() async
}
