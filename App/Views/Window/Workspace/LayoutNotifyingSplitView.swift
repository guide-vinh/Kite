import AppKit

/// An `NSSplitView` that calls `didLayout` after each layout pass.
///
/// `NSSplitView` sends no delegate callback once it is attached to its window with its final size, so the
/// workspace uses this hook to apply the persisted divider positions deterministically. Its divider is drawn clear:
/// the panes are floating panels and the gap between them shows the shell (`FloatingPanelView`).
///
/// While the leading pane is hidden (Maximize Terminal hides the main panel) there is no divider to drag, yet AppKit
/// may still answer a hit at the shown pane's leading edge with the split view itself (macOS 27.0.1, hosted gate
/// 48559020880: the window's top row at y 1 hit `LayoutNotifyingSplitView`, so the maximized terminal's title band did
/// not move the window). Such a hit goes to the shown pane at its leading edge instead, where its window-drag band is
/// (`FloatingPanelView.dragBandHeight`, `TitlebarBandHitTests`).
final class LayoutNotifyingSplitView: NSSplitView {
    /// How far inside the shown pane's leading edge a hit on the split view itself is passed on to the pane.
    private static let leadingEdgeInset: CGFloat = 1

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

    override func hitTest(_ point: NSPoint) -> NSView? {
        let hit = super.hitTest(point)
        guard hit === self, let pane = paneShownAfterHiddenLeadingPane else {
            return hit
        }
        let local = superview.map { convert(point, from: $0) } ?? point
        let edge = NSPoint(
            x: isVertical ? max(local.x, pane.frame.minX + Self.leadingEdgeInset) : local.x,
            y: isVertical ? local.y : max(local.y, pane.frame.minY + Self.leadingEdgeInset)
        )
        return pane.hitTest(edge) ?? hit
    }

    /// The first shown pane while the leading pane is hidden; `nil` while the leading pane is shown.
    private var paneShownAfterHiddenLeadingPane: NSView? {
        guard arrangedSubviews.first?.isHidden == true else {
            return nil
        }
        return arrangedSubviews.first { !$0.isHidden }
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
