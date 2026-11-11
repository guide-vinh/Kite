import CoreKit
import Foundation
import ImageIO

/// Decodes local image files with ImageIO, off the caller's actor (a nonisolated `async` method of a `Sendable`
/// value runs on the global executor). The file size is checked before reading and the pixel count from the file's
/// header before decoding, so a huge image is never decoded. The first frame is decoded upright: the EXIF orientation
/// of JPEG and HEIC photos is applied. Only `file:` URLs are read.
public struct ImageIOImageFileLoader: ImageFileLoading {
    public init() {}

    public func load(_ url: URL, limits: ImageFileLimits) async -> ImageFileLoadResult {
        guard url.isFileURL, let fileSize = Self.regularFileSize(of: url) else {
            return .unreadable
        }
        guard fileSize <= limits.maxFileSize else {
            return .tooLarge
        }
        let options = [kCGImageSourceShouldCache: false] as CFDictionary
        guard fileSize > 0, let source = CGImageSourceCreateWithURL(url as CFURL, options),
              CGImageSourceGetCount(source) > 0, let size = Self.pixelSize(of: source)
        else {
            return .undecodable
        }
        guard size.width * size.height <= limits.maxPixelCount else {
            return .tooLarge
        }
        guard let image = Self.uprightImage(from: source, longestSide: max(size.width, size.height)) else {
            return .undecodable
        }
        return .image(DecodedImage(image: image, fileSize: fileSize))
    }

    /// The size of the regular file at `url` (a symbolic link counts as its target); `nil` when there is none.
    private static func regularFileSize(of url: URL) -> Int64? {
        let values: URLResourceValues
        do {
            values = try url.resolvingSymlinksInPath().resourceValues(forKeys: [.isRegularFileKey, .fileSizeKey])
        } catch {
            return nil
        }
        guard values.isRegularFile == true, let size = values.fileSize else {
            return nil
        }
        return Int64(size)
    }

    /// The first frame's pixel size from the file's header (nothing decoded yet).
    private static func pixelSize(of source: CGImageSource) -> (width: Int, height: Int)? {
        guard let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
              let width = properties[kCGImagePropertyPixelWidth] as? Int,
              let height = properties[kCGImagePropertyPixelHeight] as? Int,
              width > 0, height > 0
        else {
            return nil
        }
        return (width, height)
    }

    /// The first frame at full size with the EXIF orientation applied (a "thumbnail" as large as the image).
    private static func uprightImage(from source: CGImageSource, longestSide: Int) -> CGImage? {
        let options = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceThumbnailMaxPixelSize: longestSide,
        ] as CFDictionary
        return CGImageSourceCreateThumbnailAtIndex(source, 0, options)
    }
}
