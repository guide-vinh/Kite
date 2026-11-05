import AppKit

/// An `NSSplitView` that calls `didLayout` after each layout pass.
///
/// `NSSplitView` sends no delegate callback once it is attached to its window with its final size, so the
/// workspace uses this hook to apply the persisted divider positions deterministically. Its divider is drawn clear:
/// the panes are floating panels and the gap between them shows the shell (`FloatingPanelView`).
final class LayoutNotifyingSplitView: NSSplitView {
    override var dividerColor: NSColor {
        .clear
    }

    /// Called on the main thread after `layout()` has positioned the panes.
    var didLayout: (@MainActor (NSSplitView) -> Void)?

    override func layout() {
        super.layout()
        didLayout?(self)
    }
}
