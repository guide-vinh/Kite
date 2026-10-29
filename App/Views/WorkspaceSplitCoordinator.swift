import AppKit
import SwiftUI

/// Owns the workspace's two `NSSplitView`s and bridges their delegate callbacks to `WorkspaceLayoutViewModel`.
///
/// The outer split view is `sidebar | right`; the right pane is an inner split view `main / bottom`.
/// Initial divider positions come from the view model, applied after the first layout pass in a window.
/// Afterwards only divider moves are reported: a resize notification counts as a divider move only when the split
/// view's own size is unchanged (since macOS 12 the notification's `userInfo` is set for window resizes too, so it
/// cannot tell them apart). On window resizes only the main area changes size.
@MainActor
final class WorkspaceSplitCoordinator: NSObject, NSSplitViewDelegate {
    private let layout: WorkspaceLayoutViewModel
    private let sidebarHost = NSHostingView(rootView: AnyView(EmptyView()))
    private let mainHost = NSHostingView(rootView: AnyView(EmptyView()))
    private let bottomHost = NSHostingView(rootView: AnyView(EmptyView()))
    private let outerSplit = LayoutNotifyingSplitView()
    private let innerSplit = LayoutNotifyingSplitView()
    /// Split views already positioned from the stored sizes, with their size at the last resize notification.
    private var laidOutSizes: [ObjectIdentifier: CGSize] = [:]
    private var isApplyingLayout = false

    init(layout: WorkspaceLayoutViewModel) {
        self.layout = layout
        super.init()
    }

    /// Builds the split view hierarchy once and returns the outer split view.
    func makeSplitView() -> NSSplitView {
        for host in [sidebarHost, mainHost, bottomHost] {
            host.sizingOptions = []
        }
        configure(innerSplit, isVertical: false, panes: [mainHost, bottomHost])
        innerSplit.setHoldingPriority(Layout.mainPaneHoldingPriority, forSubviewAt: 0)
        innerSplit.setHoldingPriority(Layout.sidePaneHoldingPriority, forSubviewAt: 1)
        configure(outerSplit, isVertical: true, panes: [sidebarHost, innerSplit])
        outerSplit.setHoldingPriority(Layout.sidePaneHoldingPriority, forSubviewAt: 0)
        outerSplit.setHoldingPriority(Layout.mainPaneHoldingPriority, forSubviewAt: 1)
        return outerSplit
    }

    /// The pane hosting the sidebar (read-only; used by tests to check sizes).
    var sidebarPane: NSView {
        sidebarHost
    }

    /// The pane hosting the bottom panel (read-only; used by tests to check sizes).
    var bottomPane: NSView {
        bottomHost
    }

    /// Replaces the SwiftUI content of the three panes.
    func update(sidebar: AnyView, main: AnyView, bottom: AnyView) {
        sidebarHost.rootView = sidebar
        mainHost.rootView = main
        bottomHost.rootView = bottom
    }

    // MARK: NSSplitViewDelegate

    func splitView(
        _ splitView: NSSplitView,
        constrainMinCoordinate _: CGFloat,
        ofSubviewAt _: Int
    ) -> CGFloat {
        positionRange(for: splitView).lowerBound
    }

    func splitView(
        _ splitView: NSSplitView,
        constrainMaxCoordinate _: CGFloat,
        ofSubviewAt _: Int
    ) -> CGFloat {
        positionRange(for: splitView).upperBound
    }

    /// Only the main area (`mainHost`, or the inner split view holding it) grows or shrinks when the window resizes.
    func splitView(_: NSSplitView, shouldAdjustSizeOfSubview view: NSView) -> Bool {
        view === mainHost || view === innerSplit
    }

    func splitViewDidResizeSubviews(_ notification: Notification) {
        guard let splitView = notification.object as? NSSplitView, !isApplyingLayout,
              let previousSize = laidOutSizes[ObjectIdentifier(splitView)]
        else {
            return // Programmatic change, or not yet positioned from the stored sizes (`didLayout` does that).
        }
        laidOutSizes[ObjectIdentifier(splitView)] = splitView.bounds.size
        guard splitView.bounds.size == previousSize else {
            return // The split view itself was resized (window resize), not a divider move.
        }
        reportDividerPosition(of: splitView)
    }

    // MARK: Private

    private func configure(_ splitView: LayoutNotifyingSplitView, isVertical: Bool, panes: [NSView]) {
        splitView.isVertical = isVertical
        splitView.dividerStyle = .thin
        splitView.delegate = self
        splitView.didLayout = { [weak self] laidOut in
            self?.applyInitialLayoutIfNeeded(to: laidOut)
        }
        for pane in panes {
            splitView.addArrangedSubview(pane)
        }
    }

    /// Allowed divider positions: the pane's min/max from `Layout`, never squeezing the main area below its min.
    private func positionRange(for splitView: NSSplitView) -> ClosedRange<CGFloat> {
        let divider = splitView.dividerThickness
        if splitView === outerSplit {
            let lower = CGFloat(Layout.sidebarMinWidth)
            let fit = splitView.bounds.width - divider - CGFloat(Layout.mainAreaMinWidth)
            return lower ... max(lower, min(CGFloat(Layout.sidebarMaxWidth), fit))
        }
        let available = splitView.bounds.height - divider
        let lower = max(CGFloat(Layout.mainAreaMinHeight), available - CGFloat(Layout.bottomPanelMaxHeight))
        let upper = available - CGFloat(Layout.bottomPanelMinHeight)
        return lower ... max(lower, upper)
    }

    /// Sets the divider from the persisted size once, after the split view's first layout pass in a window
    /// with a real size. Called from `LayoutNotifyingSplitView.didLayout`.
    private func applyInitialLayoutIfNeeded(to splitView: NSSplitView) {
        guard laidOutSizes[ObjectIdentifier(splitView)] == nil,
              splitView.window != nil, !splitView.bounds.isEmpty
        else {
            return
        }
        let position = if splitView === outerSplit {
            CGFloat(layout.sidebarWidth)
        } else {
            splitView.bounds.height - splitView.dividerThickness - CGFloat(layout.bottomPanelHeight)
        }
        isApplyingLayout = true
        splitView.setPosition(position, ofDividerAt: 0)
        isApplyingLayout = false
        laidOutSizes[ObjectIdentifier(splitView)] = splitView.bounds.size
    }

    /// Reports the pane size to the view model when it differs from the stored one (layout passes without a real
    /// move also post resize notifications).
    private func reportDividerPosition(of splitView: NSSplitView) {
        if splitView === outerSplit {
            let width = Double(sidebarHost.frame.width)
            if abs(width - layout.sidebarWidth) >= Layout.paneSizeChangeThreshold {
                layout.updateSidebarWidth(width)
            }
        } else {
            let height = Double(bottomHost.frame.height)
            if abs(height - layout.bottomPanelHeight) >= Layout.paneSizeChangeThreshold {
                layout.updateBottomPanelHeight(height)
            }
        }
    }
}
