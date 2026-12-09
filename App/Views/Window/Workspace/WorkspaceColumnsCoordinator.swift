import AppKit
import SwiftUI

/// Owns the workspace's `sidebar | main area` split view (`WorkspaceColumnSplitView`, Kite's own since Floating Glass
/// piece E1, replacing `NavigationSplitView`) and bridges its delegate callbacks to `WorkspaceLayoutViewModel`. The
/// main area is the `main / bottom` split view of `mainBottom` (`WorkspaceSplitCoordinator`), arranged directly as the
/// trailing pane.
///
/// - **Width.** The sidebar opens at the stored width, applied after the first layout pass in a window. Afterwards only
///   divider moves are reported: a resize notification counts as a divider move only when the split view's own size is
///   unchanged. When the split view itself is resized (window resize, the rail column expanding or collapsing), the
///   stored width is applied again, clamped so the main area keeps `Layout.mainAreaTerminalWidth` while the sidebar is
///   above its minimum (`SidebarWidthRule`, UX2-01: the sidebar gives way first): a clamp forced by a narrow window
///   is never stored, and the sidebar regrows to the stored width once the window has the room (the
///   request that did not fit is in effect retried at each width change of the split view).
/// - **Limits.** A drag stays within the scaled minimum (`Layout.sidebarMinimumWidth(at:)`) … `Layout.sidebarMaxWidth`
///   and never squeezes the main area below `Layout.mainAreaTerminalWidth` (the same rule); the sidebar cannot be
///   collapsed by a drag.
/// - **Text size.** A change of the UI text size re-applies the width the view model now holds (a following sidebar
///   moves; a user's width stays, clamped to the new minimum). It is not reported as a drag.
/// - **Tool windows.** `setSidebarVisible(_:)` hides the sidebar pane (a hidden arranged subview is collapsed: no
///   space, no divider). Nothing is reported or stored while it is hidden, a window or rail change then does not open
///   it, and showing it again puts it back at the stored width.
/// - **Divider.** Invisible (zero thickness, clear); its hit area is the gutter between the sidebar and the main
///   panel, below the window-drag band of the panel's top row (`FloatingPanelView.dragBandFrame`).
@MainActor
final class WorkspaceColumnsCoordinator: NSObject, NSSplitViewDelegate {
    private let layout: WorkspaceLayoutViewModel
    /// The main area's `main / bottom` split view.
    let mainBottom: WorkspaceSplitCoordinator
    private let sidebarHost = NSHostingView(rootView: AnyView(EmptyView()))
    private let splitView = WorkspaceColumnSplitView()
    private var mainPane: NSView?
    /// Size of the split view at the last resize notification; nil until positioned from the stored width.
    private var laidOutSize: CGSize?
    private var isApplyingLayout = false
    /// Sidebar width last set programmatically (possibly clamped by a narrow window). Layout passes that leave the
    /// sidebar at this width are not divider moves, so a clamp is never saved as the user's width.
    private var appliedSidebarWidth: CGFloat?
    /// Height of the band at the top of the gutter that drags the window instead (the main panel's top gutter and
    /// title-bar row); the divider's hit area starts below it.
    private var dragBandHeight: CGFloat = 0

    init(layout: WorkspaceLayoutViewModel) {
        self.layout = layout
        mainBottom = WorkspaceSplitCoordinator(layout: layout)
        super.init()
    }

    /// Builds the split view once and returns it.
    func makeSplitView() -> NSSplitView {
        sidebarHost.sizingOptions = []
        let main = mainBottom.makeSplitView()
        mainPane = main
        splitView.addArrangedSubview(sidebarHost)
        splitView.addArrangedSubview(main)
        splitView.isVertical = true
        splitView.delegate = self
        splitView.didLayout = { [weak self] _ in
            self?.applyInitialLayoutIfNeeded()
        }
        splitView.setHoldingPriority(Layout.sidePaneHoldingPriority, forSubviewAt: 0)
        splitView.setHoldingPriority(Layout.mainPaneHoldingPriority, forSubviewAt: 1)
        return splitView
    }

    /// The pane hosting the sidebar (read-only; used by tests to check sizes).
    var sidebarPane: NSView {
        sidebarHost
    }

    /// Replaces the SwiftUI content of the sidebar pane.
    func update(sidebar: AnyView) {
        sidebarHost.rootView = sidebar
    }

    /// The title-bar row height: the gutter beside the main panel's top row drags the window, so the divider's hit
    /// area starts below it.
    func update(titleRowHeight: CGFloat) {
        dragBandHeight = Layout.shellMainPanelInsets.top + titleRowHeight
    }

    /// The window's UI text size (`\.uiScale`). A change that moves the sidebar re-applies the divider; a change
    /// that does not, or an unchanged scale, does nothing (no layout pass, no store write).
    func update(scale newScale: UIScale) {
        guard layout.update(scale: newScale), laidOutSize != nil, !sidebarHost.isHidden else {
            return
        }
        applyStoredWidth()
    }

    /// Shows or hides the sidebar pane. Hiding it while keyboard focus is inside it leaves the focus to the window, so
    /// no key goes to a hidden list.
    func setSidebarVisible(_ visible: Bool) {
        guard sidebarHost.isHidden == visible else {
            return
        }
        if !visible, let window = splitView.window, let responder = window.firstResponder as? NSView,
           responder.isDescendant(of: sidebarHost)
        {
            window.makeFirstResponder(nil)
        }
        isApplyingLayout = true
        sidebarHost.isHidden = !visible
        splitView.adjustSubviews()
        isApplyingLayout = false
        guard visible else {
            return
        }
        if laidOutSize == nil {
            splitView.needsLayout = true // Hidden since the window opened: the next pass positions it (`didLayout`).
        } else {
            applyStoredWidth()
            laidOutSize = splitView.bounds.size
        }
    }

    // MARK: NSSplitViewDelegate

    func splitView(_: NSSplitView, constrainMinCoordinate _: CGFloat, ofSubviewAt _: Int) -> CGFloat {
        widthRange.lowerBound
    }

    func splitView(_: NSSplitView, constrainMaxCoordinate _: CGFloat, ofSubviewAt _: Int) -> CGFloat {
        widthRange.upperBound
    }

    func splitView(_: NSSplitView, canCollapseSubview _: NSView) -> Bool {
        false // Only the tool windows hide the sidebar.
    }

    /// Only the main area grows or shrinks when the window resizes.
    func splitView(_: NSSplitView, shouldAdjustSizeOfSubview view: NSView) -> Bool {
        view === mainPane
    }

    /// The gutter after the sidebar, below the window-drag band, is the divider's hit area.
    func splitView(_ splitView: NSSplitView, additionalEffectiveRectOfDividerAt _: Int) -> NSRect {
        guard !sidebarHost.isHidden else {
            return .zero
        }
        let below = belowDragBand(in: splitView)
        return NSRect(x: sidebarHost.frame.maxX, y: below.minY, width: Layout.panelGutter, height: below.height)
    }

    /// AppKit widens the zero-thickness divider's own hit area by a few points on each side, over the whole height:
    /// in the window-drag band that took the double click from the band's `WindowDragView`s (TITLEZOOM7,
    /// `TitlebarBandHitTests`: win:261,8 hit this split view), so the divider's own rect also starts below the band.
    func splitView(
        _ splitView: NSSplitView, effectiveRect proposedEffectiveRect: NSRect, forDrawnRect _: NSRect,
        ofDividerAt _: Int
    ) -> NSRect {
        proposedEffectiveRect.intersection(belowDragBand(in: splitView))
    }

    /// The split view's bounds without the window-drag band at its top.
    private func belowDragBand(in splitView: NSSplitView) -> NSRect {
        let height = max(0, splitView.bounds.height - dragBandHeight)
        let originY = splitView.isFlipped ? splitView.bounds.height - height : 0
        return NSRect(x: splitView.bounds.minX, y: originY, width: splitView.bounds.width, height: height)
    }

    func splitViewDidResizeSubviews(_: Notification) {
        guard !isApplyingLayout, !sidebarHost.isHidden, let previousSize = laidOutSize else {
            // Programmatic change, the sidebar hidden, or not yet positioned from the stored width (`didLayout`).
            return
        }
        laidOutSize = splitView.bounds.size
        guard splitView.bounds.size == previousSize else {
            // The split view itself was resized (window or rail column), not a divider move: re-apply the stored
            // width, clamped so the main area keeps its terminal width (the sidebar regrows when the window does).
            applyStoredWidth()
            return
        }
        reportSidebarWidth()
    }

    // MARK: Private

    /// Allowed sidebar widths (`SidebarWidthRule`, UX2-01): `Layout`'s min/max, giving way so the main area keeps
    /// `Layout.mainAreaTerminalWidth` while the sidebar is above its minimum.
    private var widthRange: ClosedRange<CGFloat> {
        let rule = SidebarWidthRule(
            minimum: CGFloat(layout.sidebarMinimumWidth),
            maximum: CGFloat(Layout.sidebarMaxWidth),
            mainPreferred: CGFloat(Layout.mainAreaTerminalWidth)
        )
        return rule.range(available: splitView.bounds.width - splitView.dividerThickness)
    }

    /// Sets the sidebar from the stored width once, after the split view's first layout pass in a window with a real
    /// size. Called from `WorkspaceColumnSplitView.didLayout`.
    private func applyInitialLayoutIfNeeded() {
        guard laidOutSize == nil, !sidebarHost.isHidden, splitView.window != nil, !splitView.bounds.isEmpty else {
            return
        }
        applyStoredWidth()
        laidOutSize = splitView.bounds.size
    }

    /// Puts the divider at the stored width, clamped to `widthRange`. Not reported to the view model: a clamp forced
    /// by a narrow window must not overwrite the user's width.
    private func applyStoredWidth() {
        let range = widthRange
        let wanted = min(max(CGFloat(layout.sidebarWidth), range.lowerBound), range.upperBound)
        isApplyingLayout = true
        splitView.setPosition(wanted, ofDividerAt: 0)
        isApplyingLayout = false
        appliedSidebarWidth = sidebarHost.frame.width
    }

    /// Reports the sidebar width to the view model when it differs from the last applied one (layout passes without a
    /// real move also post resize notifications); the view model ignores pixel rounding.
    private func reportSidebarWidth() {
        let width = sidebarHost.frame.width
        if let applied = appliedSidebarWidth, abs(Double(width - applied)) < Layout.paneSizeChangeThreshold {
            return
        }
        appliedSidebarWidth = nil
        layout.sidebarDidResize(to: Double(width))
    }
}
