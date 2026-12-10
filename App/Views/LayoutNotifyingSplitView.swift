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
    /// Called for a double click on the divider (within `dividerHitSlop` of it, the gap between the panels); single
    /// clicks and drags go to `NSSplitView` as before.
    var didDoubleClickDivider: (@MainActor () -> Void)?
    /// How far from the divider line, on each side, a double click still counts (the panels' gutter).
    var dividerHitSlop: CGFloat = 0

    override func layout() {
        super.layout()
        didLayout?(self)
    }

    override func mouseDown(with event: NSEvent) {
        guard event.clickCount == 2, let didDoubleClickDivider,
              isOnDivider(convert(event.locationInWindow, from: nil))
        else {
            super.mouseDown(with: event)
            return
        }
        didDoubleClickDivider()
    }

    /// Whether `point` (in this view) is on the first divider: between the first two visible panes, `dividerHitSlop`
    /// wider on each side.
    func isOnDivider(_ point: NSPoint) -> Bool {
        let visible = arrangedSubviews.filter { !$0.isHidden }
        guard visible.count >= 2 else {
            return false
        }
        let first = visible[0].frame
        let second = visible[1].frame
        let span = isVertical
            ? (min(first.maxX, second.minX) - dividerHitSlop) ... (max(first.maxX, second.minX) + dividerHitSlop)
            : (min(first.maxY, second.minY) - dividerHitSlop) ... (max(first.maxY, second.minY) + dividerHitSlop)
        return span.contains(isVertical ? point.x : point.y)
    }
}
