import CoreGraphics
import Foundation

/// LF.curline: which editor lines show the current-line band in a window screenshot. Each line is sampled at one
/// point right of its text (`point`); the most common colour is the plain background, and a line whose sample
/// differs from it by more than `Limits.currentLineChannelTolerance` in a channel carries a band.
public enum CurrentLineBands {
    /// The sample point of a line, in global points: `inset` left of the visible right edge (the editor's text area
    /// is as wide as its longest line, so it is cut at the window's edge), at the line's middle.
    public static func point(
        line: CGRect,
        editor: CGRect,
        window: CGRect,
        inset: CGFloat = Limits.currentLineSampleInset
    ) -> CGPoint {
        CGPoint(x: min(editor.maxX, window.maxX) - inset, y: line.midY)
    }

    /// The RGB of the pixel under `point` (global points) in a screenshot of the window at `window`; `nil` outside.
    public static func color(at point: CGPoint, window: CGRect, in image: RGBAImage) -> [UInt8]? {
        guard window.width > 0 else { return nil }
        let scale = CGFloat(image.width) / window.width
        let x = Int(((point.x - window.minX) * scale).rounded(.down))
        let y = Int(((point.y - window.minY) * scale).rounded(.down))
        guard x >= 0, y >= 0, x < image.width, y < image.height else { return nil }
        let offset = image.offset(x: x, y: y)
        return Array(image.bytes[offset ..< offset + 3])
    }

    /// The lines (keys of `samples`) whose colour is not the most common one, ascending.
    public static func banded(_ samples: [Int: [UInt8]]) -> [Int] {
        var counts: [[UInt8]: Int] = [:]
        for color in samples.values {
            counts[color, default: 0] += 1
        }
        let ranked = counts
            .sorted { $0.value != $1.value ? $0.value > $1.value : $0.key.lexicographicallyPrecedes($1.key) }
        guard let background = ranked.first?.key else { return [] }
        return samples.filter { !similar($0.value, background) }.map(\.key).sorted()
    }

    private static func similar(_ lhs: [UInt8], _ rhs: [UInt8]) -> Bool {
        zip(lhs, rhs).allSatisfy { abs(Int($0) - Int($1)) <= Limits.currentLineChannelTolerance }
    }
}
