import AppKit

/// The pixels of a window capture (`SnapshotRenderer.capture`) in sRGB, row by row, with the row length and the
/// capture's pixels per point.
struct SettingsCapture {
    let pixels: [RGBA]
    let columns: Int
    let scale: CGFloat

    init(bitmap: NSBitmapImageRep, scale: CGFloat) {
        var pixels: [RGBA] = []
        pixels.reserveCapacity(bitmap.pixelsWide * bitmap.pixelsHigh)
        for y in 0 ..< bitmap.pixelsHigh {
            for x in 0 ..< bitmap.pixelsWide {
                let color = bitmap.colorAt(x: x, y: y)?.usingColorSpace(.sRGB)
                pixels.append(RGBA(
                    red: Double(color?.redComponent ?? 0),
                    green: Double(color?.greenComponent ?? 0),
                    blue: Double(color?.blueComponent ?? 0),
                    alpha: Double(color?.alphaComponent ?? 0)
                ))
            }
        }
        self.pixels = pixels
        columns = bitmap.pixelsWide
        self.scale = scale
    }
}
