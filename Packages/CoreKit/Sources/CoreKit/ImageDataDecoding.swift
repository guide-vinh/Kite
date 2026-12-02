import Foundation

/// Decodes image bytes held in memory (CHATVIEW: an image inside a session transcript), off the caller's actor.
/// Nothing is written to disk and nothing is fetched.
public protocol ImageDataDecoding: Sendable {
    /// Decodes the first frame of `data` upright, its longest side at most `maxPixelSize` pixels (`nil`: full size),
    /// checking the byte count and the header's pixel count against `limits` before decoding.
    func decode(_ data: Data, maxPixelSize: Int?, limits: ImageFileLimits) async -> ImageFileLoadResult
}
