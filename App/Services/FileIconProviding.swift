import AppKit

/// Looks up the system icon of a file type or an item on disk. Implementations run off the main actor; callers
/// cache the results (`FileIconStore`).
protocol FileIconProviding: Sendable {
    /// The icon for `key` (a generic document icon when the system knows none).
    func icon(for key: FileIconKey) async -> NSImage
}
