import AppKit

/// The workspace's `sidebar | main area` split view (Kite's own, `WorkspaceColumnsCoordinator`): it draws no divider
/// at all (zero thickness, clear colour), so the sidebar and the gutter before the main panel are the one shell
/// (`ShellGlassBackground`) with no seam; the divider's hit area is the gutter
/// (`NSSplitViewDelegate.splitView(_:additionalEffectiveRectOfDividerAt:)`). Calls `didLayout` after each layout pass,
/// as `LayoutNotifyingSplitView` does, so the stored sidebar width is applied once the split view has its real size.
final class WorkspaceColumnSplitView: NSSplitView {
    override var dividerThickness: CGFloat {
        0
    }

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
