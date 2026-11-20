import CoreGraphics
import Darwin
import IOSurface

/// The terminal view's own copy of its drawn pixels (brief T17 round B2): a bitmap in the destination's pixel format
/// and colour space, whose user space is flipped and in points like the view. The renderer draws changed rows into
/// it; a scroll moves its pixel rows up in place (`shiftUp`), so only the rows a scroll exposes are drawn again; the
/// view then copies it to the screen in `draw(_:)`. For the layer (round B5, `format.isLayerSurface`) the bitmap is
/// an IOSurface that becomes the layer's contents; its pixels are written only between `lock()` and `unlock()`.
final class TerminalBackingStore {
    let format: TerminalBackingFormat
    let context: CGContext
    /// The layer's surface over the same pixels as `context`; nil for a plain bitmap.
    let surface: IOSurfaceRef?
    /// For a layer surface: the `TerminalLayerCopyHistory` generation whose pixels it holds; nil while blank.
    var generation: Int?
    /// Bytes per pixel of the 32-bit formats the store is made in.
    static let bytesPerPixel = 4
    static let bitsPerComponent = 8
    static let bitsPerPixel = bytesPerPixel * bitsPerComponent

    /// A store of `format`, or nil when CoreGraphics (or IOSurface) cannot make such a bitmap.
    init?(format: TerminalBackingFormat) {
        guard format.pixelWidth > 0, format.pixelHeight > 0 else {
            return nil
        }
        let surface = format.isLayerSurface
            ? TerminalBackingSurface.make(format, bytesPerPixel: Self.bytesPerPixel) : nil
        if format.isLayerSurface, surface == nil {
            return nil
        }
        guard let context = CGContext(
            data: surface.map { IOSurfaceGetBaseAddress($0) },
            width: format.pixelWidth,
            height: format.pixelHeight,
            bitsPerComponent: Self.bitsPerComponent,
            bytesPerRow: surface.map { IOSurfaceGetBytesPerRow($0) } ?? format.pixelWidth * Self.bytesPerPixel,
            space: format.colorSpace,
            bitmapInfo: format.bitmapInfo
        ), context.data != nil else {
            return nil
        }
        self.format = format
        self.context = context
        self.surface = surface
        // Flipped user space in points: origin at the top left, y down (like `TerminalGridView`).
        context.translateBy(x: 0, y: CGFloat(format.pixelHeight))
        context.scaleBy(x: format.scale, y: -format.scale)
    }

    /// Moves every pixel row up by `pixels` rows, or down for a negative `pixels` (brief KX-07): the rows moved past
    /// an edge are lost; the rows uncovered at the other edge keep their old pixels until they are drawn again. Does
    /// nothing unless 0 < |`pixels`| < the height.
    func shiftUp(byPixels pixels: Int) {
        let distance = abs(pixels)
        guard distance > 0, distance < format.pixelHeight, let data = context.data else {
            return
        }
        let bytesPerRow = context.bytesPerRow
        let kept = (format.pixelHeight - distance) * bytesPerRow
        // Both ranges lie inside the bitmap: up, rows `distance ..< height` move to `0 ..< height - distance`; down,
        // the other way round.
        if pixels > 0 {
            memmove(data, data + distance * bytesPerRow, kept)
        } else {
            memmove(data + distance * bytesPerRow, data, kept)
        }
    }

    /// Whether the window server may still be reading the surface (a plain bitmap never is).
    var isInUse: Bool {
        surface.map { IOSurfaceIsInUse($0) } ?? false
    }

    /// Starts CPU access to the surface's pixels (read only, or read and write); nothing for a plain bitmap.
    func lock(readOnly: Bool = false) {
        if let surface {
            IOSurfaceLock(surface, readOnly ? .readOnly : [], nil)
        }
    }

    /// Ends the access `lock(readOnly:)` started, with the same `readOnly`.
    func unlock(readOnly: Bool = false) {
        if let surface {
            IOSurfaceUnlock(surface, readOnly ? .readOnly : [], nil)
        }
    }

    /// Takes `source`'s pixels (a store of the same format) moved up by `pixels` rows: rows `pixels ..< height` of
    /// `source` land on rows `0 ..< height - pixels`; the bottom `pixels` rows keep this store's old pixels until they
    /// are drawn again, as after `shiftUp`. A negative `pixels` moves them down instead (brief KX-07), and the top
    /// rows keep their old pixels. Does nothing unless the formats match and |`pixels`| < the height.
    func copy(from source: TerminalBackingStore, shiftedUpByPixels pixels: Int) {
        let distance = abs(pixels)
        guard source.format == format, distance < format.pixelHeight,
              source.context.bytesPerRow == context.bytesPerRow,
              let data = context.data, let sourceData = source.context.data
        else {
            return
        }
        let bytesPerRow = context.bytesPerRow
        let kept = (format.pixelHeight - distance) * bytesPerRow
        if pixels >= 0 {
            memcpy(data, sourceData + distance * bytesPerRow, kept)
        } else {
            memcpy(data + distance * bytesPerRow, sourceData, kept)
        }
    }

    /// Takes `source`'s pixel rows in `ranges` (a store of the same format), in place, each range clamped to the
    /// bitmap; the other rows keep this store's pixels. Does nothing unless the formats match.
    func copy(from source: TerminalBackingStore, pixelRows ranges: [Range<Int>]) {
        guard source.format == format, source.context.bytesPerRow == context.bytesPerRow,
              let data = context.data, let sourceData = source.context.data
        else {
            return
        }
        let bytesPerRow = context.bytesPerRow
        for range in ranges {
            let rows = range.clamped(to: 0 ..< format.pixelHeight)
            if !rows.isEmpty {
                let offset = rows.lowerBound * bytesPerRow
                memcpy(data + offset, sourceData + offset, rows.count * bytesPerRow)
            }
        }
    }

    /// An image of the store's current pixels that reads the bitmap in place (no copy). Valid only until the store
    /// is drawn into again; `draw(_:)` draws it at once and drops it.
    func image() -> CGImage? {
        guard let data = context.data else {
            return nil
        }
        // The provider keeps the context, which owns the pixels, alive as long as the image exists.
        let owner = Unmanaged.passRetained(context).toOpaque()
        let byteCount = format.pixelHeight * context.bytesPerRow
        guard let provider = CGDataProvider(
            dataInfo: owner, data: data, size: byteCount, releaseData: Self.releaseOwner
        ) else {
            Unmanaged<CGContext>.fromOpaque(owner).release()
            return nil
        }
        return CGImage(
            width: format.pixelWidth,
            height: format.pixelHeight,
            bitsPerComponent: Self.bitsPerComponent,
            bitsPerPixel: Self.bitsPerPixel,
            bytesPerRow: context.bytesPerRow,
            space: format.colorSpace,
            bitmapInfo: CGBitmapInfo(rawValue: format.bitmapInfo),
            provider: provider,
            decode: nil,
            shouldInterpolate: false,
            intent: .defaultIntent
        )
    }

    private static let releaseOwner: CGDataProviderReleaseDataCallback = { info, _, _ in
        guard let info else {
            return
        }
        Unmanaged<CGContext>.fromOpaque(info).release()
    }
}
