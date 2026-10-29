import AppKit

/// An `NSSplitView` that calls `didLayout` after each layout pass.
///
/// `NSSplitView` sends no delegate callback once it is attached to its window with its final size, so the
/// workspace uses this hook to apply the persisted divider positions deterministically.
final class LayoutNotifyingSplitView: NSSplitView {
    /// Called on the main thread after `layout()` has positioned the panes.
    var didLayout: (@MainActor (NSSplitView) -> Void)?

    override func layout() {
        super.layout()
        didLayout?(self)
    }
}
