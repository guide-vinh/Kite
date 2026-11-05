import CoreGraphics

/// What a `TerminalBackingStore` is made for: the pixel size, scale, colour space and pixel layout of the context
/// `draw(_:)` draws into. A store whose format differs is replaced (and drawn in full), so copying it to the screen
/// is a plain pixel copy with no scaling or colour conversion.
struct TerminalBackingFormat: Equatable {
    let pixelWidth: Int
    let pixelHeight: Int
    /// Device pixels per point.
    let scale: CGFloat
    let colorSpace: CGColorSpace
    let bitmapInfo: UInt32
    /// The store is an IOSurface shown as the layer's contents (round B5), not a bitmap copied in `draw(_:)`.
    var isLayerSurface = false
}
