import AppKit
import IOSurface

/// The layer's surfaces while the view cannot be seen (brief T17-mem). Each surface is the view's size in device
/// pixels (25 MB at 200 × 60 @2×) and the layer cycles through up to `TerminalKitLimits.maxLayerSurfaces`. A view
/// in a background tab (its container, an ancestor, is hidden), in a miniaturised window or in a window that is fully
/// covered drops them, and its next update once it is on screen again makes a new surface and draws every row. Only
/// the pixels' memory is released: the engine, the display link and the cursor blink keep running.
extension TerminalGridView {
    /// Bytes of the IOSurfaces the layer holds (the shown store and its spares); read by tests and the memory suite.
    var layerSurfaceBytes: Int {
        ([layerBacking.store] + layerBacking.spares).reduce(0) { total, store in
            total + (store?.surface.map { IOSurfaceGetAllocSize($0) } ?? 0)
        }
    }

    /// Whether the view's pixels can be seen: in a window that is visible (not fully covered) and not miniaturised,
    /// with neither the view nor an ancestor hidden.
    var isOnScreen: Bool {
        guard let window, !isHiddenOrHasHiddenAncestor else {
            return false
        }
        return isWindowVisible(window) && !isWindowMiniaturized(window)
    }

    /// AppKit calls it for the view's own `isHidden` and for an ancestor's (a background tab's container).
    override func viewDidHide() {
        super.viewDidHide()
        visibilityDidChange()
    }

    override func viewDidUnhide() {
        super.viewDidUnhide()
        visibilityDidChange()
    }

    /// Off screen: releases the surfaces. Back on screen after a release: marks every row in both states and asks
    /// for display, so the next `updateLayer()` makes a new surface and draws it in full.
    func visibilityDidChange() {
        guard isOnScreen else {
            releaseLayerSurfaces()
            return
        }
        guard layerBacking.store == nil else {
            return
        }
        backing.markAll()
        layerBacking.markAll()
        needsDisplay = true
    }

    /// Drops the store, the surfaces and the layer's contents unless nothing is held.
    func releaseLayerSurfaces() {
        guard layerBacking.store != nil || layer?.contents != nil else {
            return
        }
        releaseBackingStore()
    }

    /// Moves the miniaturise and occlusion observers from `oldWindow` to `newWindow` (`viewWillMove(toWindow:)`).
    func observeWindowVisibility(from oldWindow: NSWindow?, to newWindow: NSWindow?) {
        let center = NotificationCenter.default
        let selector = #selector(windowVisibilityDidChange(_:))
        for name in Self.windowVisibilityNotifications {
            center.removeObserver(self, name: name, object: oldWindow)
            if let newWindow {
                center.addObserver(self, selector: selector, name: name, object: newWindow)
            }
        }
    }

    private static let windowVisibilityNotifications: [NSNotification.Name] = [
        NSWindow.didMiniaturizeNotification,
        NSWindow.didDeminiaturizeNotification,
        NSWindow.didChangeOcclusionStateNotification,
    ]

    @objc private func windowVisibilityDidChange(_: Notification) {
        visibilityDidChange()
    }
}
