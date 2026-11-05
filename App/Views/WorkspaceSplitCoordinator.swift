import AppKit
import SwiftUI

/// Owns the workspace's `main / bottom` `NSSplitView` and bridges its delegate callbacks to
/// `WorkspaceLayoutViewModel`. (The sidebar column is a `NavigationSplitView` column, see `WorkspaceSplitView`.)
///
/// The initial divider position comes from the view model, applied after the first layout pass in a window.
/// Afterwards only divider moves are reported: a resize notification counts as a divider move only when the split
/// view's own size is unchanged (since macOS 12 the notification's `userInfo` is set for window resizes too, so it
/// cannot tell them apart). On window resizes only the main area changes size.
///
/// Floating Glass: each pane is a `FloatingPanelView` (rounded, stroke, two shadows, inset by `Layout.panelGutter`)
/// around its `NSHostingView`; the divider is drawn clear, so the gutter between the panels shows the shell's glass.
/// Panel heights (stored, reported, clamped) are the panes' heights, gutters included.
@MainActor
final class WorkspaceSplitCoordinator: NSObject, NSSplitViewDelegate {
    private let layout: WorkspaceLayoutViewModel
    private let mainHost = NSHostingView(rootView: AnyView(EmptyView()))
    private let bottomHost = NSHostingView(rootView: AnyView(EmptyView()))
    private lazy var mainPanel = FloatingPanelView(content: mainHost, insets: Layout.shellMainPanelInsets)
    private lazy var bottomPanel = FloatingPanelView(content: bottomHost, insets: Layout.shellBottomPanelInsets)
    private let splitView = LayoutNotifyingSplitView()
    /// Size of the split view at the last resize notification; nil until positioned from the stored size.
    private var laidOutSize: CGSize?
    private var isApplyingLayout = false
    /// Panel height last set programmatically (possibly clamped by a small window). Layout passes that leave the
    /// panel at this height are not divider moves, so a clamp is never saved as the user's height.
    private var appliedBottomHeight: CGFloat?

    init(layout: WorkspaceLayoutViewModel) {
        self.layout = layout
        super.init()
    }

    /// Builds the split view once and returns it.
    func makeSplitView() -> NSSplitView {
        for (host, panel) in [(mainHost, mainPanel), (bottomHost, bottomPanel)] {
            host.sizingOptions = []
            splitView.addArrangedSubview(panel)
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
        bottomPanel
    }

    /// Replaces the SwiftUI content of the two panes.
    func update(main: AnyView, bottom: AnyView) {
        mainHost.rootView = main
        bottomHost.rootView = bottom
    }

    /// Gives both panels `palette`'s stroke (`PanelStroke`) and shadow (`ChipShadow`, `PanelShadow`) colours.
    func update(palette: Palette) {
        for panel in [mainPanel, bottomPanel] {
            panel.strokeColor = KiteTheme.nsColor(.panelStroke, theme: palette.theme)
            panel.contactShadowColor = KiteTheme.nsColor(.chipShadow, theme: palette.theme)
            panel.ambientShadowColor = KiteTheme.nsColor(.panelShadow, theme: palette.theme)
        }
    }

    /// The title-bar row height (`TitlebarGeometry.rowHeight`): the gutter beside and above the main panel's top row
    /// moves the window like the row (`FloatingPanelView.dragBandHeight`).
    func update(titleRowHeight: CGFloat) {
        if mainPanel.dragBandHeight != titleRowHeight {
            mainPanel.dragBandHeight = titleRowHeight
        }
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
        view === mainPanel
    }

    func splitViewDidResizeSubviews(_: Notification) {
        guard !isApplyingLayout, let previousSize = laidOutSize else {
            return // Programmatic change, or not yet positioned from the stored size (`didLayout` does that).
        }
        laidOutSize = splitView.bounds.size
        guard splitView.bounds.size == previousSize else {
            // The split view itself was resized (window resize), not a divider move: re-apply the stored panel
            // height, clamped so the main area keeps its minimum (the panel regrows when the window does).
            applyStoredPosition()
            return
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
        applyStoredPosition()
        laidOutSize = splitView.bounds.size
    }

    /// Puts the divider where the stored panel height wants it, clamped to `positionRange`. Not reported to the
    /// view model: a clamp forced by a small window must not overwrite the user's panel height.
    private func applyStoredPosition() {
        let wanted = splitView.bounds.height - splitView.dividerThickness - CGFloat(layout.bottomPanelHeight)
        let range = positionRange
        isApplyingLayout = true
        splitView.setPosition(min(max(wanted, range.lowerBound), range.upperBound), ofDividerAt: 0)
        isApplyingLayout = false
        appliedBottomHeight = bottomPanel.frame.height
    }

    /// Reports the panel height to the view model when it differs from both the stored one and the last applied one
    /// (layout passes without a real move also post resize notifications).
    private func reportBottomPanelHeight() {
        let height = bottomPanel.frame.height
        if let applied = appliedBottomHeight, abs(Double(height - applied)) < Layout.paneSizeChangeThreshold {
            return
        }
        appliedBottomHeight = nil
        if abs(Double(height) - layout.bottomPanelHeight) >= Layout.paneSizeChangeThreshold {
            layout.updateBottomPanelHeight(Double(height))
        }
    }
}
