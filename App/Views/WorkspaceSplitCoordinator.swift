import AppKit
import SwiftUI

/// Owns the workspace's `main / bottom` `NSSplitView` and bridges its delegate callbacks to
/// `WorkspaceLayoutViewModel`. (The sidebar column is a `NavigationSplitView` column, see `WorkspaceSplitView`.)
///
/// The initial divider position comes from the view model, applied after the first layout pass in a window.
/// Afterwards only divider moves are reported: a resize notification counts as a divider move only when the split
/// view's own size is unchanged (since macOS 12 the notification's `userInfo` is set for window resizes too, so it
/// cannot tell them apart). On window resizes only the main area changes size.
@MainActor
final class WorkspaceSplitCoordinator: NSObject, NSSplitViewDelegate {
    private let layout: WorkspaceLayoutViewModel
    private let mainHost = NSHostingView(rootView: AnyView(EmptyView()))
    private let bottomHost = NSHostingView(rootView: AnyView(EmptyView()))
    private let splitView = LayoutNotifyingSplitView()
    /// Size of the split view at the last resize notification; nil until positioned from the stored size.
    private var laidOutSize: CGSize?
    private var isApplyingLayout = false

    init(layout: WorkspaceLayoutViewModel) {
        self.layout = layout
        super.init()
    }

    /// Builds the split view once and returns it.
    func makeSplitView() -> NSSplitView {
        for host in [mainHost, bottomHost] {
            host.sizingOptions = []
            splitView.addArrangedSubview(host)
        }
        splitView.isVertical = false
        splitView.dividerStyle = .thin
        splitView.delegate = self
        splitView.didLayout = { [weak self] _ in
            self?.applyInitialLayoutIfNeeded()
        }
        splitView.setHoldingPriority(Layout.mainPaneHoldingPriority, forSubviewAt: 0)
        splitView.setHoldingPriority(Layout.sidePaneHoldingPriority, forSubviewAt: 1)
        return splitView
    }

    /// The pane hosting the bottom panel (read-only; used by tests to check sizes).
    var bottomPane: NSView {
        bottomHost
    }

    /// Replaces the SwiftUI content of the two panes.
    func update(main: AnyView, bottom: AnyView) {
        mainHost.rootView = main
        bottomHost.rootView = bottom
    }

    // MARK: NSSplitViewDelegate

    func splitView(
        _: NSSplitView,
        constrainMinCoordinate _: CGFloat,
        ofSubviewAt _: Int
    ) -> CGFloat {
        positionRange.lowerBound
    }

    func splitView(
        _: NSSplitView,
        constrainMaxCoordinate _: CGFloat,
        ofSubviewAt _: Int
    ) -> CGFloat {
        positionRange.upperBound
    }

    /// Only the main area grows or shrinks when the window resizes.
    func splitView(_: NSSplitView, shouldAdjustSizeOfSubview view: NSView) -> Bool {
        view === mainHost
    }

    func splitViewDidResizeSubviews(_: Notification) {
        guard !isApplyingLayout, let previousSize = laidOutSize else {
            return // Programmatic change, or not yet positioned from the stored size (`didLayout` does that).
        }
        laidOutSize = splitView.bounds.size
        guard splitView.bounds.size == previousSize else {
            return // The split view itself was resized (window resize), not a divider move.
        }
        reportBottomPanelHeight()
    }

    // MARK: Private

    /// Allowed divider positions: the panel's min/max from `Layout`, never squeezing the main area below its min.
    private var positionRange: ClosedRange<CGFloat> {
        let available = splitView.bounds.height - splitView.dividerThickness
        let lower = max(CGFloat(Layout.mainAreaMinHeight), available - CGFloat(Layout.bottomPanelMaxHeight))
        let upper = available - CGFloat(Layout.bottomPanelMinHeight)
        return lower ... max(lower, upper)
    }

    /// Sets the divider from the persisted size once, after the split view's first layout pass in a window
    /// with a real size. Called from `LayoutNotifyingSplitView.didLayout`.
    private func applyInitialLayoutIfNeeded() {
        guard laidOutSize == nil, splitView.window != nil, !splitView.bounds.isEmpty else {
            return
        }
        let position = splitView.bounds.height - splitView.dividerThickness - CGFloat(layout.bottomPanelHeight)
        isApplyingLayout = true
        splitView.setPosition(position, ofDividerAt: 0)
        isApplyingLayout = false
        laidOutSize = splitView.bounds.size
    }

    /// Reports the panel height to the view model when it differs from the stored one (layout passes without a
    /// real move also post resize notifications).
    private func reportBottomPanelHeight() {
        let height = Double(bottomHost.frame.height)
        if abs(height - layout.bottomPanelHeight) >= Layout.paneSizeChangeThreshold {
            layout.updateBottomPanelHeight(height)
        }
    }
}
