import AppKit

/// Makes the sidebar | main divider of the enclosing `NSSplitView` (the one `NavigationSplitView` creates)
/// invisible while keeping its resize hit area (Floating Glass: no edge on the shell; Lead must-fix M1).
///
/// `NavigationSplitView` gives no way to set its split view's `dividerColor` or thickness (the app's own split view
/// overrides them, `LayoutNotifyingSplitView`). Two things draw the grey line, both found with public `NSView` API
/// only (no private class names):
/// - the split view's divider, a thin subview that is not one of its arranged panes: its `alphaValue` becomes 0 (it
///   stays in the hierarchy; the split view keeps handling the divider's mouse events);
/// - the sidebar pane itself, which draws a hairline just past its trailing edge (views do not clip by default since
///   macOS 14): the pane that holds this view gets `clipsToBounds`.
/// Applied when this view joins the window and after every pane resize (`NSSplitView.didResizeSubviewsNotification`),
/// in case AppKit re-creates the divider.
final class SplitDividerHidingView: NSView {
    private weak var splitView: NSSplitView?
    private var resizeObserver: NSObjectProtocol?

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        detach()
        guard window != nil, let split = Self.enclosingSplitView(of: self) else {
            return
        }
        splitView = split
        resizeObserver = NotificationCenter.default.addObserver(
            forName: NSSplitView.didResizeSubviewsNotification, object: split, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.apply()
            }
        }
        apply()
    }

    override func hitTest(_: NSPoint) -> NSView? {
        nil // A probe only: clicks go to the sidebar under it.
    }

    private func apply() {
        guard let splitView else {
            return
        }
        Self.hideDividers(of: splitView)
        if let pane = Self.pane(of: splitView, containing: self), !pane.clipsToBounds {
            pane.clipsToBounds = true
        }
    }

    private func detach() {
        if let resizeObserver {
            NotificationCenter.default.removeObserver(resizeObserver)
        }
        resizeObserver = nil
        splitView = nil
    }

    /// The nearest `NSSplitView` above `view`.
    static func enclosingSplitView(of view: NSView) -> NSSplitView? {
        var current = view.superview
        while let candidate = current {
            if let split = candidate as? NSSplitView {
                return split
            }
            current = candidate.superview
        }
        return nil
    }

    /// The subviews of `split` that draw a divider: not an arranged pane, and no thicker than the divider across the
    /// split's axis.
    static func dividerViews(of split: NSSplitView) -> [NSView] {
        let panes = Set(split.arrangedSubviews.map(ObjectIdentifier.init))
        return split.subviews.filter { subview in
            guard !panes.contains(ObjectIdentifier(subview)), !subview.isHidden else {
                return false
            }
            let across = split.isVertical ? subview.frame.width : subview.frame.height
            return across > 0 && across <= split.dividerThickness
        }
    }

    /// The arranged pane of `split` that `view` is inside.
    static func pane(of split: NSSplitView, containing view: NSView) -> NSView? {
        split.arrangedSubviews.first { view.isDescendant(of: $0) }
    }

    static func hideDividers(of split: NSSplitView) {
        for divider in dividerViews(of: split) where divider.alphaValue != 0 {
            divider.alphaValue = 0
        }
    }
}
