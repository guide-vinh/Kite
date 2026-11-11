import Foundation

/// Decodes image files for the image preview and the Markdown preview. Disk work and decoding run off the caller's
/// actor; only local files are read (nothing is fetched).
public protocol ImageFileLoading: Sendable {
    /// Reads and decodes `url`, checking its file size and pixel count against `limits` before decoding.
    func load(_ url: URL, limits: ImageFileLimits) async -> ImageFileLoadResult
}
