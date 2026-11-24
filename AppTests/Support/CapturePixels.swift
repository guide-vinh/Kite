import AppKit

/// Reads a window capture (`SnapshotRenderer.capture`, `TerminalGridCapture.overlay`) at a view's place, in sRGB.
/// Points are measured from the captured frame view's top-left corner.
@MainActor
enum CapturePixels {
    /// The largest per-channel difference (0...1) at which two captured pixels count as the same colour: the capture
    /// goes through the window's colour space and back, so 8-bit values move by a step or two.
    static let tolerance = 0.03

    /// `view`'s place in `frameView`, from `frameView`'s top-left corner, in points.
    static func place(of view: NSView, in frameView: NSView) -> CGRect {
        let rect = frameView.convert(view.bounds, from: view)
        let top = frameView.isFlipped ? rect.minY : frameView.bounds.height - rect.maxY
        return CGRect(x: rect.minX, y: top, width: rect.width, height: rect.height)
    }

    /// The pixel of `image` (a capture of `frameView`) at `point`.
    static func color(in image: NSBitmapImageRep, at point: CGPoint, frameView: NSView) -> NSColor? {
        let scale = CGFloat(image.pixelsWide) / frameView.bounds.width
        return image.colorAt(x: Int(point.x * scale), y: Int(point.y * scale))?.usingColorSpace(.sRGB)
    }

    /// How many pixels inside `rect` differ from `background` by more than `tolerance`, looking at every `step`-th
    /// pixel in each direction (the text, cursor and marks drawn on a plain background).
    static func inkPixels(
        in image: NSBitmapImageRep, rect: CGRect, frameView: NSView, background: NSColor, step: Int
    ) -> Int {
        let scale = CGFloat(image.pixelsWide) / frameView.bounds.width
        let columns = stride(from: Int(rect.minX * scale), to: Int(rect.maxX * scale), by: step)
        let rows = stride(from: Int(rect.minY * scale), to: Int(rect.maxY * scale), by: step)
        var count = 0
        for row in rows {
            for column in columns {
                if let pixel = image.colorAt(x: column, y: row)?.usingColorSpace(.sRGB), !same(pixel, background) {
                    count += 1
                }
            }
        }
        return count
    }

    /// The most frequent colour inside `rect` (every `step`-th pixel, 8-bit channels): a terminal's background, which
    /// covers far more of it than its text. Read from the capture itself, so the window's colour conversions apply to
    /// it as to the pixels it is compared with.
    static func dominantColor(
        in image: NSBitmapImageRep, rect: CGRect, frameView: NSView, step: Int
    ) -> NSColor? {
        let scale = CGFloat(image.pixelsWide) / frameView.bounds.width
        var counts: [UInt32: Int] = [:]
        for row in stride(from: Int(rect.minY * scale), to: Int(rect.maxY * scale), by: step) {
            for column in stride(from: Int(rect.minX * scale), to: Int(rect.maxX * scale), by: step) {
                guard let pixel = image.colorAt(x: column, y: row)?.usingColorSpace(.sRGB) else {
                    continue
                }
                counts[key(pixel), default: 0] += 1
            }
        }
        return counts.max { $0.value < $1.value }.map { color(key: $0.key) }
    }

    private static func key(_ color: NSColor) -> UInt32 {
        let channel = { (value: CGFloat) in UInt32((min(max(value, 0), 1) * 255).rounded()) }
        return channel(color.redComponent) << 16 | channel(color.greenComponent) << 8 | channel(color.blueComponent)
    }

    private static func color(key: UInt32) -> NSColor {
        let channel = { (shift: UInt32) in CGFloat((key >> shift) & 0xFF) / 255 }
        return NSColor(srgbRed: channel(16), green: channel(8), blue: channel(0), alpha: 1)
    }

    /// `first` and `second` within `tolerance` on every channel (sRGB, alpha ignored).
    static func same(_ first: NSColor, _ second: NSColor) -> Bool {
        guard let lhs = first.usingColorSpace(.sRGB), let rhs = second.usingColorSpace(.sRGB) else {
            return false
        }
        return abs(lhs.redComponent - rhs.redComponent) <= tolerance
            && abs(lhs.greenComponent - rhs.greenComponent) <= tolerance
            && abs(lhs.blueComponent - rhs.blueComponent) <= tolerance
    }

    /// The mean of the sRGB channels (0 black, 1 white).
    static func brightness(_ color: NSColor) -> Double {
        guard let srgb = color.usingColorSpace(.sRGB) else {
            return .nan
        }
        return Double(srgb.redComponent + srgb.greenComponent + srgb.blueComponent) / 3
    }
}
