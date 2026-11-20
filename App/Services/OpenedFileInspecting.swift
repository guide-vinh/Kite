import Foundation

/// Checks a file on disk before it is opened on its own (FR-PRJ-11); `FileManagerOpenedFileInspector`, a fake in tests.
protocol OpenedFileInspecting: Sendable {
    /// The file in canonical form with its folder, or why it cannot be opened.
    func inspect(_ url: URL) async throws(FileOpenError) -> OpenedFile
}
