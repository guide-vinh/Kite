import AppKit
import CoreGraphics
import CoreKit
import Foundation
import ImageIO

/// Decodes one candidate project icon file small: PNG, ICO, ICNS and the other ImageIO formats (the largest frame of a
/// multi-size file within the pixel limit), SVG through AppKit. The file size is checked before reading and the pixel
/// count from the header before decoding. The result has its transparent margins trimmed (`ProjectIconTrimmer`) and
/// fits `ProjectIconLimits.pixelSize`. Synchronous: callers run it off the main actor.
struct ProjectIconDecoder: Sendable {
    static let vectorExtension = "svg"

    /// `nil` when the file is too large, not an image, or fully transparent.
    func decode(_ url: URL, limits: ProjectIconLimits) -> CGImage? {
        guard let size = Self.regularFileSize(of: url), size > 0, size <= limits.maxFileSize else {
            return nil
        }
        let decodeSide = limits.pixelSize * FileSystemLimits.projectIconDecodeHeadroom
        let image = url.pathExtension.lowercased() == Self.vectorExtension
            ? Self.rasterizedVector(url, side: decodeSide)
            : Self.raster(url, side: decodeSide, maxPixelCount: limits.maxPixelCount)
        return image.flatMap {
            ProjectIconTrimmer.trimmed(
                $0, alphaThreshold: FileSystemLimits.projectIconTrimAlphaThreshold, maxSide: limits.pixelSize
            )
        }
    }

    /// The largest frame within `maxPixelCount`, decoded to at most `side` pixels on its longest side.
    private static func raster(_ url: URL, side: Int, maxPixelCount: Int) -> CGImage? {
        let options = [kCGImageSourceShouldCache: false] as CFDictionary
        guard let source = CGImageSourceCreateWithURL(url as CFURL, options) else {
            return nil
        }
        let frames = (0 ..< CGImageSourceGetCount(source)).compactMap { index -> (index: Int, area: Int)? in
            guard let area = pixelArea(of: source, at: index), area <= maxPixelCount else {
                return nil
            }
            return (index, area)
        }
        guard let largest = frames.max(by: { $0.area < $1.area }) else {
            return nil
        }
        let thumbnail = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceThumbnailMaxPixelSize: side,
        ] as CFDictionary
        return CGImageSourceCreateThumbnailAtIndex(source, largest.index, thumbnail)
    }

    /// An SVG drawn to fit a `side` × `side` square (AppKit reads it; it fetches nothing).
    private static func rasterizedVector(_ url: URL, side: Int) -> CGImage? {
        guard let image = NSImage(contentsOf: url), image.size.width > 0, image.size.height > 0,
              let context = ProjectIconTrimmer.rgbaContext(width: side, height: side)
        else {
            return nil
        }
        let factor = min(Double(side) / image.size.width, Double(side) / image.size.height)
        let width = image.size.width * factor, height = image.size.height * factor
        let rect = CGRect(x: (Double(side) - width) / 2, y: (Double(side) - height) / 2, width: width, height: height)
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(cgContext: context, flipped: false)
        image.draw(in: rect)
        NSGraphicsContext.restoreGraphicsState()
        return context.makeImage()
    }

    private static func pixelArea(of source: CGImageSource, at index: Int) -> Int? {
        guard let properties = CGImageSourceCopyPropertiesAtIndex(source, index, nil) as? [CFString: Any],
              let width = properties[kCGImagePropertyPixelWidth] as? Int,
              let height = properties[kCGImagePropertyPixelHeight] as? Int,
              width > 0, height > 0
        else {
            return nil
        }
        return width * height
    }

    /// The size of the regular file at `url` (a symbolic link counts as its target); `nil` when there is none.
    private static func regularFileSize(of url: URL) -> Int64? {
        let keys: Set<URLResourceKey> = [.isRegularFileKey, .fileSizeKey]
        guard let values = try? url.resolvingSymlinksInPath().resourceValues(forKeys: keys), // Gone: no icon.
              values.isRegularFile == true, let size = values.fileSize
        else {
            return nil
        }
        return Int64(size)
    }
}
