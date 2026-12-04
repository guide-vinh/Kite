import AppKit
import Testing

/// Whether a window point lies in the region AppKit hands the window server as "blocks a window move": the views'
/// area a title-bar drag does not start in (`NSWindow._regionForOpaqueViewsBlockingDraggableFrame:`, a CGS region,
/// read with `CGSPointInRegion`). Private API, test-only: it is the region the window server moves the window by, so a
/// real pointer drag in the title-bar row moves the window exactly where this answers `false`. Below the title-bar
/// row everything blocks; in it, without Kite's shields, only the traffic lights do.
@MainActor
enum WindowDragRegionProbe {
    private typealias RegionFunction = @convention(c) (NSWindow, Selector, CGRect) -> OpaquePointer?
    private typealias PointInRegion = @convention(c) (OpaquePointer, UnsafePointer<CGPoint>) -> Bool

    static func blocksMove(at point: NSPoint, in window: NSWindow) throws -> Bool {
        let selector = NSSelectorFromString("_regionForOpaqueViewsBlockingDraggableFrame:")
        let method = try #require(class_getInstanceMethod(NSWindow.self, selector), "AppKit has the region method")
        let regionFor = unsafeBitCast(method_getImplementation(method), to: RegionFunction.self)
        let symbol = try #require(dlsym(dlopen(nil, RTLD_NOW), "CGSPointInRegion"), "CoreGraphics has CGSPointInRegion")
        let contains = unsafeBitCast(symbol, to: PointInRegion.self)
        let frame = try #require(window.contentView?.superview?.bounds)
        guard let region = regionFor(window, selector, frame) else {
            return false
        }
        var location = CGPoint(x: point.x, y: point.y)
        return contains(region, &location)
    }
}
