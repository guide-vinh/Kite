import Foundation

/// Screenshot comparisons of the editor-group checks: how many pixels two window screenshots differ in (U: Show
/// Whitespace drew something), and the mean luminance of one (K: the dark launch is darker than the light one).
public enum EditorImageCompare {
    /// Rec. 601 luma weights of red, green and blue.
    static let lumaWeights = (red: 0.299, green: 0.587, blue: 0.114)
    /// Index of alpha in an RGBA pixel (the colour channels come before it).
    static let alphaChannel = 3

    /// Pixels whose red, green or blue differ by more than `EditorLimits.changedChannelDelta`; `nil` when the sizes
    /// differ (the window changed size: no comparison).
    public static func changedPixels(_ first: RGBAImage, _ second: RGBAImage) -> Int? {
        guard first.width == second.width, first.height == second.height else { return nil }
        var changed = 0
        for y in 0 ..< first.height {
            for x in 0 ..< first.width {
                let a = first.offset(x: x, y: y)
                let b = second.offset(x: x, y: y)
                let differs = (0 ..< alphaChannel).contains { channel in
                    abs(Int(first.bytes[a + channel]) - Int(second.bytes[b + channel])) > EditorLimits
                        .changedChannelDelta
                }
                if differs {
                    changed += 1
                }
            }
        }
        return changed
    }

    /// Mean Rec. 601 luminance (0–255) of the opaque pixels; `nil` for an empty or fully transparent image.
    public static func meanLuminance(_ image: RGBAImage) -> Double? {
        var total = 0.0
        var count = 0
        for y in 0 ..< image.height {
            for x in 0 ..< image.width {
                let index = image.offset(x: x, y: y)
                guard image.bytes[index + alphaChannel] > 0 else { continue }
                total += lumaWeights.red * Double(image.bytes[index])
                    + lumaWeights.green * Double(image.bytes[index + 1])
                    + lumaWeights.blue * Double(image.bytes[index + 2])
                count += 1
            }
        }
        return count == 0 ? nil : total / Double(count)
    }
}
