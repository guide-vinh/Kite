import CoreKit
import Foundation
import ImageIO

/// Decodes in-memory image bytes with ImageIO, off the caller's actor (CHATVIEW thumbnails and the image viewer). The
/// byte count is checked first and the pixel count from the header before decoding; the first frame is decoded
/// upright (EXIF orientation applied), downscaled with `kCGImageSourceThumbnailMaxPixelSize` when asked.
public struct ImageIOImageDataDecoder: ImageDataDecoding {
    public init() {}

    public func decode(_ data: Data, maxPixelSize: Int?, limits: ImageFileLimits) async -> ImageFileLoadResult {
        guard data.count <= limits.maxFileSize else {
            return .tooLarge
        }
        let options = [kCGImageSourceShouldCache: false] as CFDictionary
        guard !data.isEmpty, let source = CGImageSourceCreateWithData(data as CFData, options),
              CGImageSourceGetCount(source) > 0, let size = Self.pixelSize(of: source)
        else {
            return .undecodable
        }
        guard size.width * size.height <= limits.maxPixelCount else {
            return .tooLarge
        }
        let longest = max(size.width, size.height)
        let side = maxPixelSize.map { min($0, longest) } ?? longest
        let thumbnailOptions = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceThumbnailMaxPixelSize: max(side, 1),
        ] as CFDictionary
        guard let image = CGImageSourceCreateThumbnailAtIndex(source, 0, thumbnailOptions) else {
            return .undecodable
        }
        return .image(DecodedImage(image: image, fileSize: Int64(data.count)))
    }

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
}
