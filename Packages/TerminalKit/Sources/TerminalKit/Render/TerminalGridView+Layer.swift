import AppKit
import TerminalCore

/// The scroll shift in AppKit's real display cycle (brief T17 round B5). For a layer-backed view AppKit hands
/// `draw(_:)` a display-list context, which the backing store cannot copy into (and whose bitmap getters hit
/// CoreGraphics' invalid-context path), so every display drew every invalidated row again. Instead the view updates
/// its layer itself: `updateLayer()` keeps the backing store as IOSurfaces in the window's pixel format (bounds ×
/// backing scale, the window's colour space) and shows the current one as the layer's contents. An update copies the
/// shown surface into another one (shifted up for a scroll), draws only the marked rows there and shows it, so the
/// surface the window server reads is never written. `draw(_:)` still serves `cacheDisplay` and other bitmap contexts.
extension TerminalGridView {
    /// AppKit calls `updateLayer()` instead of `draw(_:)` when the layer needs display, unless a surface could not
    /// be made (then `draw(_:)` draws directly, as before round B5).
    override var wantsUpdateLayer: Bool {
        !backing.layerStoreFailed
    }

    override func updateLayer() {
        guard let layer else {
            return
        }
        guard let format = layerBackingFormat() else {
            layer.contents = nil // nothing to show yet: the view has no size
            return
        }
        guard let shown = currentStore(for: format, in: &layerBacking),
              let surface = updatedLayerSurface(from: shown)
        else {
            logger.error("Terminal layer surface unavailable; drawing rows directly")
            backing.layerStoreFailed = true
            needsDisplay = true
            return
        }
        layer.contentsGravity = .topLeft
        layer.contentsScale = format.scale
        layer.contents = surface
        backing.lastPath = .layerContents
    }

    /// The store format for the layer: the view's bounds at the window's backing scale, in the window's colour
    /// space, 32-bit premultiplied BGRA, as an IOSurface; nil while the view is empty.
    func layerBackingFormat() -> TerminalBackingFormat? {
        let scale = backingScale(window)
        let pixelWidth = Int((bounds.width * scale).rounded(.up))
        let pixelHeight = Int((bounds.height * scale).rounded(.up))
        guard scale > 0, pixelWidth > 0, pixelHeight > 0 else {
            return nil
        }
        return TerminalBackingFormat(
            pixelWidth: pixelWidth,
            pixelHeight: pixelHeight,
            scale: scale,
            colorSpace: backingColorSpace,
            bitmapInfo: TerminalRenderLayout.backingBitmapInfo,
            isLayerSurface: true
        )
    }

    /// The surface to show: `shown`'s when nothing changed, else another surface that takes `shown`'s pixels
    /// (shifted for a scroll) and the marked rows, and becomes the store; nil when no surface can be made.
    private func updatedLayerSurface(from shown: TerminalBackingStore) -> IOSurfaceRef? {
        guard !layerBacking.isClean else {
            return shown.surface
        }
        guard let next = nextLayerStore(after: shown) else {
            return nil
        }
        let work = layerBacking.take()
        shown.lock(readOnly: true)
        next.lock()
        draw(work, into: next, shiftingFrom: shown)
        next.unlock()
        shown.unlock(readOnly: true)
        layerBacking.spares.append(shown)
        layerBacking.store = next
        return next.surface
    }

    /// A spare surface the window server is not reading, else a new one while under `maxLayerSurfaces`, else the
    /// oldest spare; nil when a new one is needed and cannot be made.
    private func nextLayerStore(after shown: TerminalBackingStore) -> TerminalBackingStore? {
        if let index = layerBacking.spares.firstIndex(where: { !$0.isInUse }) {
            return layerBacking.spares.remove(at: index)
        }
        if layerBacking.spares.count + 1 < TerminalKitLimits.maxLayerSurfaces {
            return TerminalBackingStore(format: shown.format)
        }
        return layerBacking.spares.isEmpty ? nil : layerBacking.spares.removeFirst()
    }
}
