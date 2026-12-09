import CoreGraphics

/// How a project icon sits in its avatar (VIRAIL): an opaque app icon (an `.appiconset` image, an Android launcher
/// icon: a full square or a rounded one) fills the tile; an icon with transparency (a logo or a round mark, already
/// trimmed to its edges) is inset by `Layout.projectIconTransparentInset` on the white plate, so the tile's corners do
/// not cut it and it does not read as clipped bars. Pure.
enum ProjectIconFit: Sendable, Equatable {
    case fill
    case inset

    /// `.fill` when at least `minCoverage` of the image's pixels are at least `alphaThreshold` opaque (a rounded app
    /// icon's transparent corners stay under the margin), otherwise `.inset`; `.inset` when the pixels cannot be read.
    static func of(
        _ image: CGImage,
        minCoverage: Double = Limits.projectIconFillCoverage,
        alphaThreshold: UInt8 = Limits.projectIconOpaqueAlpha
    ) -> ProjectIconFit {
        guard let coverage = coverage(of: image, alphaThreshold: alphaThreshold) else {
            return .inset
        }
        return coverage >= minCoverage ? .fill : .inset
    }

    /// The share of `image`'s pixels at least `alphaThreshold` opaque; `nil` when it cannot be drawn.
    static func coverage(of image: CGImage, alphaThreshold: UInt8) -> Double? {
        let width = image.width, height = image.height
        guard width > 0, height > 0, let space = CGColorSpace(name: CGColorSpace.sRGB),
              let context = CGContext(
                  data: nil, width: width, height: height, bitsPerComponent: bitsPerComponent,
                  bytesPerRow: width * bytesPerPixel, space: space,
                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
              )
        else {
            return nil
        }
        context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
        guard let data = context.data else {
            return nil
        }
        let pixels = data.bindMemory(to: UInt8.self, capacity: width * height * bytesPerPixel)
        var opaque = 0
        for index in 0 ..< width * height where pixels[index * bytesPerPixel + alphaOffset] >= alphaThreshold {
            opaque += 1
        }
        return Double(opaque) / Double(width * height)
    }

    private static let bitsPerComponent = 8
    private static let bytesPerPixel = 4
    /// Alpha is the last byte of each RGBA pixel.
    private static let alphaOffset = 3
}
