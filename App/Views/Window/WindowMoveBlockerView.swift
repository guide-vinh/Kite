import AppKit

/// Keeps a drag on a view in the title-bar area from moving the window (DRAGTABS, PO on 0.1.9: dragging a file tab
/// moved the whole window and never reordered it). An empty view behind a tab chip (or the Info / Chat button), in no
/// hit test, that keeps a `TitlebarDragShield` over the same area in the window's title-bar view (the traffic lights'
/// superview).
///
/// Why: the editor tab band (and the maximized terminal panel's header) is the window's title-bar row, and a drag
/// there is run by the window server from the window's drag region, before the app sees it and whether or not the
/// pointer hovered first (DT.pointer 11:07: a hover-based hold let the real drag move the window). AppKit takes out
/// of that region what the title-bar view's controls block (the traffic lights); the window's SwiftUI root hosting
/// view reports nothing from the views inside it, neither SwiftUI's gesture areas nor Kite's AppKit views (measured
/// with `_regionForOpaqueViewsBlockingDraggableFrame:`: a control added to the frame or title-bar view is in it,
/// nothing added under the content view is). So the shield lives in the title-bar view, sized to this view's visible
/// part. It follows this view on every window update (`NSWindow.didUpdateNotification`: layout, scrolling and moves of
/// any ancestor all end in one), changing its frame only when it differs. The empty strip space (`WindowDragView`) has
/// no blocker, so it still moves the window.
final class WindowMoveBlockerView: NSView {
    private let shield = TitlebarDragShield(frame: .zero)
    private var observer: (any NSObjectProtocol)?
    private let pointerTrace = TabDragPointerTrace()

    /// The shield's frame in the title-bar view, while this view is in a window (read by tests).
    var shieldFrame: NSRect? {
        shield.superview == nil ? nil : shield.frame
    }

    override var mouseDownCanMoveWindow: Bool {
        false
    }

    override func hitTest(_: NSPoint) -> NSView? {
        nil
    }

    override func viewWillMove(toWindow newWindow: NSWindow?) {
        super.viewWillMove(toWindow: newWindow)
        if let observer {
            NotificationCenter.default.removeObserver(observer)
        }
        observer = nil
        shield.removeFromSuperview()
        pointerTrace.stop()
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        guard let window else { return }
        observer = NotificationCenter.default.addObserver(
            forName: NSWindow.didUpdateNotification, object: window, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.placeShield() }
        }
        placeShield()
        pointerTrace.start(over: self)
    }

    override func layout() {
        super.layout()
        placeShield()
    }

    /// Puts the shield over this view's visible part in the title-bar view; none while hidden or out of sight.
    func placeShield() {
        guard let titlebar = window?.standardWindowButton(.closeButton)?.superview, !isHiddenOrHasHiddenAncestor else {
            shield.removeFromSuperview()
            return
        }
        // `visibleRect` alone can come back larger than the view inside SwiftUI's hosts: only its part over bounds.
        let visible = bounds.intersection(visibleRect)
        guard !visible.isEmpty else {
            shield.removeFromSuperview()
            return
        }
        let frame = titlebar.convert(visible, from: self)
        if shield.frame != frame {
            shield.frame = frame
        }
        if shield.superview !== titlebar {
            titlebar.addSubview(shield)
        }
    }
}
