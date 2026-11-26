import Foundation

/// Says whether an image is blank or one flat colour: what `screencapture -l` returns when the calling process lacks
/// Screen Recording permission. An empty or fully transparent image is blank; an image whose pixels (all but at most
/// `Limits.uniformMaxDifferingFraction` of them) match the first pixel within `Limits.uniformChannelTolerance` is
/// uniform.
public enum PixelUniformity {
    public static func verdict(of image: RGBAImage) -> UniformityVerdict {
        guard image.pixelCount > 0 else { return .blank }
        var transparent = 0
        var differing = 0
        let first = pixel(image, x: 0, y: 0)
        for y in 0 ..< image.height {
            for x in 0 ..< image.width {
                let current = pixel(image, x: x, y: y)
                if current.alpha == 0 {
                    transparent += 1
                }
                if !similar(current, first) {
                    differing += 1
                }
            }
        }
        if transparent == image.pixelCount {
            return .blank
        }
        let allowed = Double(image.pixelCount) * Limits.uniformMaxDifferingFraction
        return Double(differing) <= allowed ? .uniform : .hasContent
    }

    public static func isBlankOrUniform(_ image: RGBAImage) -> Bool {
        verdict(of: image) != .hasContent
    }

    private struct Pixel {
        let red: UInt8
        let green: UInt8
        let blue: UInt8
        let alpha: UInt8
    }

    private static func pixel(_ image: RGBAImage, x: Int, y: Int) -> Pixel {
        let index = image.offset(x: x, y: y)
        return Pixel(
            red: image.bytes[index],
            green: image.bytes[index + 1],
            blue: image.bytes[index + 2],
            alpha: image.bytes[index + 3]
        )
    }

    private static func similar(_ lhs: Pixel, _ rhs: Pixel) -> Bool {
        close(lhs.red, rhs.red) && close(lhs.green, rhs.green) && close(lhs.blue, rhs.blue)
            && close(lhs.alpha, rhs.alpha)
    }

    private static func close(_ lhs: UInt8, _ rhs: UInt8) -> Bool {
        (lhs > rhs ? lhs - rhs : rhs - lhs) <= Limits.uniformChannelTolerance
    }
}
