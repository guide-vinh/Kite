#if DEBUG
    import AppKit

    /// SECONDSCREEN: the copy's windows are placed before AppKit orders them on screen, so a new window never shows on
    /// the main display, not even for one run-loop pass (`CGWindowList` saw each new project window there for 35–75 ms
    /// when it was placed after ordering). `NSWindow.order(_:relativeTo:)`, which `orderFront`, `makeKeyAndOrderFront`
    /// and SwiftUI's window presentation go through, is exchanged once per process with `liveCheckPlacerOrder`, which
    /// posts `willOrder` with the window and then calls AppKit's own. Only the Debug build of the harness's copy
    /// launched with the screen argument installs it (`LiveCheckWindowPlacer.installIfRequested`); nothing else
    /// changes.
    extension LiveCheckWindowPlacer {
        /// Posted on the main thread, the window as object, just before a window is ordered.
        static let willOrder = Notification.Name("LiveCheckWindowPlacer.willOrder")

        /// Exchanges the ordering method; `false` when the runtime has no such method (the placer then relies on its
        /// run-loop checks alone).
        static func exchangeOrdering() -> Bool {
            let original = #selector(NSWindow.order(_:relativeTo:))
            let replacement = #selector(NSWindow.liveCheckPlacerOrder(_:relativeTo:))
            guard let originalMethod = class_getInstanceMethod(NSWindow.self, original),
                  let replacementMethod = class_getInstanceMethod(NSWindow.self, replacement)
            else { return false }
            method_exchangeImplementations(originalMethod, replacementMethod)
            return true
        }
    }

    fileprivate extension NSWindow {
        /// After `LiveCheckWindowPlacer.exchangeOrdering`, AppKit's `order(_:relativeTo:)` runs this, and the call
        /// inside reaches AppKit's own implementation.
        @objc func liveCheckPlacerOrder(_ place: NSWindow.OrderingMode, relativeTo otherWindow: Int) {
            if place != .out {
                NotificationCenter.default.post(name: LiveCheckWindowPlacer.willOrder, object: self)
            }
            liveCheckPlacerOrder(place, relativeTo: otherWindow)
        }
    }
#endif
