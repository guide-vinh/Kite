import CoreGraphics
import Darwin

/// The terminal view's own copy of its drawn pixels (brief T17 round B2): a bitmap in the destination's pixel format
/// and colour space, whose user space is flipped and in points like the view. The renderer draws changed rows into
/// it; a scroll moves its pixel rows up in place (`shiftUp`), so only the rows a scroll exposes are drawn again; the
/// view then copies it to the screen in `draw(_:)`.
final class TerminalBackingStore {
    let format: TerminalBackingFormat
    let context: CGContext
    /// Bytes per pixel of the 32-bit formats the store is made in.
    static let bytesPerPixel = 4
    static let bitsPerComponent = 8
    static let bitsPerPixel = bytesPerPixel * bitsPerComponent

    /// A store of `format`, or nil when CoreGraphics cannot make such a bitmap.
    init?(format: TerminalBackingFormat) {
        guard format.pixelWidth > 0, format.pixelHeight > 0, let context = CGContext(
            data: nil,
            width: format.pixelWidth,
            height: format.pixelHeight,
            bitsPerComponent: Self.bitsPerComponent,
            bytesPerRow: format.pixelWidth * Self.bytesPerPixel,
            space: format.colorSpace,
            bitmapInfo: format.bitmapInfo
        ), context.data != nil else {
            return nil
        }
        self.format = format
        self.context = context
        // Flipped user space in points: origin at the top left, y down (like `TerminalGridView`).
        context.translateBy(x: 0, y: CGFloat(format.pixelHeight))
        context.scaleBy(x: format.scale, y: -format.scale)
    }

    /// Moves every pixel row up by `pixels` rows (the top `pixels` rows are lost; the bottom `pixels` rows keep their
    /// old pixels until they are drawn again). Does nothing unless 0 < `pixels` < the height.
    func shiftUp(byPixels pixels: Int) {
        guard pixels > 0, pixels < format.pixelHeight, let data = context.data else {
            return
        }
        let bytesPerRow = context.bytesPerRow
        // Both ranges lie inside the bitmap: rows `pixels ..< height` move to `0 ..< height - pixels`.
        memmove(data, data + pixels * bytesPerRow, (format.pixelHeight - pixels) * bytesPerRow)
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
