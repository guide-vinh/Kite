import CoreGraphics
import IOSurface

/// Makes the IOSurface a layer's backing store draws into (brief T17 round B5). Core Animation shows an IOSurface set
/// as a layer's `contents` without copying it (`CALayer.h`: contents is "typically a CGImageRef or an IOSurfaceRef"),
/// whereas pixels handed over as a `CGImage` are shared copy-on-write, so every later write into them page-faults.
enum TerminalBackingSurface {
    /// 32-bit BGRA, the pixel layout of `TerminalRenderLayout.backingBitmapInfo`.
    static let pixelFormat: UInt32 = 0x4247_5241 // 'BGRA'

    /// A surface of `format`'s pixel size, tagged with its colour space so Core Animation matches it like the
    /// window's own backing; nil when IOSurface cannot make one.
    static func make(_ format: TerminalBackingFormat, bytesPerPixel: Int) -> IOSurfaceRef? {
        let bytesPerRow = IOSurfaceAlignProperty(kIOSurfaceBytesPerRow, format.pixelWidth * bytesPerPixel)
        let properties: [CFString: Any] = [
            kIOSurfaceWidth: format.pixelWidth,
            kIOSurfaceHeight: format.pixelHeight,
            kIOSurfaceBytesPerElement: bytesPerPixel,
            kIOSurfaceBytesPerRow: bytesPerRow,
            kIOSurfacePixelFormat: pixelFormat,
        ]
        guard let surface = IOSurfaceCreate(properties as CFDictionary) else {
            return nil
        }
        if let colorSpace = format.colorSpace.copyPropertyList() {
            IOSurfaceSetValue(surface, kIOSurfaceColorSpace, colorSpace)
        }
        return surface
    }
}
