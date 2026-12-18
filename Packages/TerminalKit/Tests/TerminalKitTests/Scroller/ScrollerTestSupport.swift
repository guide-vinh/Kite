import AppKit
import CoreKit
import Foundation
import TerminalCore
@testable import TerminalKit
import Testing

/// Helpers for the overlay scroller tests (brief TS): a settable clock and style, a known font, and offscreen captures
/// of a view with its subviews.
@MainActor
enum ScrollerTestSupport {
    static let frame = NSRect(x: 0, y: 0, width: 643, height: 240)
    static let scale: CGFloat = 2
    /// Enough output lines that every test frame has scrollback.
    static let scrollbackLines = 80

    /// The system overlay scroller width (the old reserved width).
    static var scrollerWidth: CGFloat {
        NSScroller.scrollerWidth(for: .regular, scrollerStyle: .overlay)
    }

    static func font() -> NSFont {
        NSFont.monospacedSystemFont(ofSize: RenderTestSupport.fontSize, weight: .regular)
    }

    /// `count` lines of output, each ending in CR LF.
    static func lines(_ count: Int, prefix: String = "line") -> String {
        (0 ..< count).map { "\(prefix) \($0)\r\n" }.joined()
    }

    /// The view and its subviews drawn offscreen at `scale`, as the window would show them: `cacheDisplay`
    /// composited over the view layer's background colour (a layer-backed view paints its background that way, which
    /// `cacheDisplay` leaves transparent).
    static func cacheDisplay(_ view: NSView) throws -> NSBitmapImageRep {
        view.layoutSubtreeIfNeeded()
        let rep = try #require(NSBitmapImageRep(
            bitmapDataPlanes: nil, pixelsWide: Int(view.bounds.width * scale),
            pixelsHigh: Int(view.bounds.height * scale), bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true,
            isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0
        ))
        rep.size = view.bounds.size
        view.cacheDisplay(in: view.bounds, to: rep)
        guard let background = view.layer?.backgroundColor else {
            return rep
        }
        let drawn = try #require(rep.cgImage)
        let canvas = try #require(CGContext(
            data: nil, width: rep.pixelsWide, height: rep.pixelsHigh, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ))
        let rect = CGRect(x: 0, y: 0, width: rep.pixelsWide, height: rep.pixelsHigh)
        canvas.setFillColor(background)
        canvas.fill(rect)
        canvas.draw(drawn, in: rect)
        let composite = try NSBitmapImageRep(cgImage: #require(canvas.makeImage()))
        composite.size = view.bounds.size
        return composite
    }

    /// The device pixels (x, y from the top left) in the trailing `width` points of every row whose colour differs
    /// from `background` by more than `tolerance` in any channel.
    static func inkPixels(
        in rep: NSBitmapImageRep, trailingWidth width: CGFloat, background: TerminalRGB, tolerance: Int = 1
    ) -> [(x: Int, y: Int)] {
        let first = rep.pixelsWide - Int((width * scale).rounded(.up))
        var ink: [(x: Int, y: Int)] = []
        for y in 0 ..< rep.pixelsHigh {
            for x in first ..< rep.pixelsWide where !matches(rgb(rep, x: x, y: y), background, tolerance) {
                ink.append((x, y))
            }
        }
        return ink
    }

    static func rgb(_ rep: NSBitmapImageRep, x: Int, y: Int) -> TerminalRGB {
        guard let color = rep.colorAt(x: x, y: y)?.usingColorSpace(.sRGB) else {
            return TerminalRGB(red: 0, green: 0, blue: 0)
        }
        func channel(_ value: CGFloat) -> UInt8 {
            UInt8((min(max(value, 0), 1) * 255).rounded())
        }
        return TerminalRGB(
            red: channel(color.redComponent), green: channel(color.greenComponent), blue: channel(color.blueComponent)
        )
    }

    static func write(_ rep: NSBitmapImageRep, name: String) throws {
        guard let directory = TerminalRenderSnapshotTests.snapshotDirectory else {
            return
        }
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let png = try #require(rep.representation(using: .png, properties: [:]))
        try png.write(to: directory.appending(path: name))
    }

    private static func matches(_ lhs: TerminalRGB, _ rhs: TerminalRGB, _ tolerance: Int) -> Bool {
        abs(Int(lhs.red) - Int(rhs.red)) <= tolerance && abs(Int(lhs.green) - Int(rhs.green)) <= tolerance
            && abs(Int(lhs.blue) - Int(rhs.blue)) <= tolerance
    }
}
