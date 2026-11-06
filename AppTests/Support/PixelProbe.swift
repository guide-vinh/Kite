import AppKit
import Testing

/// Reads rendered pixels of a hosted window's content view, in sRGB.
@MainActor
enum PixelProbe {
    /// The largest per-channel difference (0...1) at which a rendered pixel counts as a given colour: rendering goes
    /// through the window's colour space and back, so 8-bit values can move by a step or two.
    static let tolerance = 3.0 / 255.0

    /// The colour drawn at `point` (points from the content view's top-left corner) after a layout and display pass.
    static func color(in window: NSWindow, at point: CGPoint) -> RGBA? {
        window.layoutIfNeeded()
        window.displayIfNeeded()
        guard let view = window.contentView,
              let bitmap = view.bitmapImageRepForCachingDisplay(in: view.bounds)
        else {
            return nil
        }
        view.cacheDisplay(in: view.bounds, to: bitmap)
        let scale = CGFloat(bitmap.pixelsWide) / max(view.bounds.width, 1)
        let color = bitmap.colorAt(x: Int(point.x * scale), y: Int(point.y * scale))?.usingColorSpace(.sRGB)
        return color.map {
            RGBA(
                red: Double($0.redComponent),
                green: Double($0.greenComponent),
                blue: Double($0.blueComponent),
                alpha: Double($0.alphaComponent)
            )
        }
    }

    /// The pixels inside `rect` (points from the content view's top-left corner), after one layout and display pass.
    static func colors(in window: NSWindow, rect: CGRect) -> [RGBA] {
        window.layoutIfNeeded()
        window.displayIfNeeded()
        guard let view = window.contentView,
              let bitmap = view.bitmapImageRepForCachingDisplay(in: view.bounds)
        else {
            return []
        }
        view.cacheDisplay(in: view.bounds, to: bitmap)
        let scale = CGFloat(bitmap.pixelsWide) / max(view.bounds.width, 1)
        var result: [RGBA] = []
        for y in Int(rect.minY * scale) ..< Int(rect.maxY * scale) {
            for x in Int(rect.minX * scale) ..< Int(rect.maxX * scale) {
                if let color = bitmap.colorAt(x: x, y: y)?.usingColorSpace(.sRGB) {
                    result.append(RGBA(
                        red: Double(color.redComponent),
                        green: Double(color.greenComponent),
                        blue: Double(color.blueComponent),
                        alpha: Double(color.alphaComponent)
                    ))
                }
            }
        }
        return result
    }

    /// Every pixel of the window's content view, row by row, after a layout and display pass.
    static func pixels(in window: NSWindow) -> [RGBA] {
        window.layoutIfNeeded()
        window.displayIfNeeded()
        guard let view = window.contentView,
              let bitmap = view.bitmapImageRepForCachingDisplay(in: view.bounds)
        else {
            return []
        }
        view.cacheDisplay(in: view.bounds, to: bitmap)
        var result: [RGBA] = []
        result.reserveCapacity(bitmap.pixelsWide * bitmap.pixelsHigh)
        for y in 0 ..< bitmap.pixelsHigh {
            for x in 0 ..< bitmap.pixelsWide {
                let color = bitmap.colorAt(x: x, y: y)?.usingColorSpace(.sRGB)
                result.append(RGBA(
                    red: Double(color?.redComponent ?? 0),
                    green: Double(color?.greenComponent ?? 0),
                    blue: Double(color?.blueComponent ?? 0),
                    alpha: Double(color?.alphaComponent ?? 0)
                ))
            }
        }
        return result
    }

    /// `true` when `actual` is `expected` within `tolerance` on every colour channel.
    static func matches(_ actual: RGBA?, _ expected: RGBA) -> Bool {
        guard let actual else {
            return false
        }
        return abs(actual.red - expected.red) <= tolerance
            && abs(actual.green - expected.green) <= tolerance
            && abs(actual.blue - expected.blue) <= tolerance
    }
}
