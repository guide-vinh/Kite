import AppKit
import SwiftUI

/// Owns the workspace's `main / bottom` `NSSplitView` and bridges its delegate callbacks to
/// `WorkspaceLayoutViewModel`. (The sidebar is the other split view's leading pane, `WorkspaceColumnsCoordinator`.)
///
/// The initial divider position comes from the view model, applied after the first layout pass in a window.
/// Afterwards only divider moves are reported: a resize notification counts as a divider move only when the split
/// view's own size is unchanged (since macOS 12 the notification's `userInfo` is set for window resizes too, so it
/// cannot tell them apart). On window resizes only the main area changes size.
///
/// Floating Glass: each pane is a `FloatingPanelView` (rounded, stroke, two shadows, inset by `Layout.panelGutter`)
/// around its `NSHostingView`; the divider is drawn clear, so the gutter between the panels shows the shell's glass.
/// Panel heights (stored, reported, clamped) are the panes' heights, gutters included.
///
/// The Terminal tool window hides the bottom pane (`setBottomVisible(_:)`): a hidden arranged subview of an
/// `NSSplitView` takes no space and has no divider; the main panel then keeps a full gutter at its bottom edge. Nothing
/// is reported while it is hidden, and showing it again puts the divider back at the stored height.
///
/// Maximize Terminal hides the main pane instead (`setMainVisible(_:)`): the bottom panel takes the full height with a
/// full gutter at its top, the gutter beside the terminal header drags the window, and nothing is reported or stored
/// until the main pane is back at the stored height. A double click on the divider calls `onDividerDoubleClick`.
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
    /// The UI text size: the main area's minimum height follows it (`Layout.mainAreaMinHeight(at:)`).
    private(set) var scale = UIScale.medium
    /// The title-bar row height (`update(titleRowHeight:)`): the bottom panel's drag band while it is alone.
    private var titleRowHeight: CGFloat = 0
    /// A double click on the divider (Maximize Terminal's toggle).
    var onDividerDoubleClick: @MainActor () -> Void = {}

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
        splitView.dividerHitSlop = Layout.panelGutter / 2
        splitView.didDoubleClickDivider = { [weak self] in
            self?.onDividerDoubleClick()
        }
        splitView.setHoldingPriority(Layout.mainPaneHoldingPriority, forSubviewAt: 0)
        splitView.setHoldingPriority(Layout.sidePaneHoldingPriority, forSubviewAt: 1)
        return splitView
    }

    /// The pane hosting the main panel (read-only; used by tests).
    var mainPane: NSView {
        mainPanel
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
        self.titleRowHeight = titleRowHeight
        if mainPanel.dragBandHeight != titleRowHeight {
            mainPanel.dragBandHeight = titleRowHeight
        }
        let bottomBand = mainPanel.isHidden ? titleRowHeight : 0
        if bottomPanel.dragBandHeight != bottomBand {
            bottomPanel.dragBandHeight = bottomBand
        }
    }

    /// The window's UI text size (`\.uiScale`). A change re-applies the stored panel height, clamped to the new main
    /// area minimum; an unchanged scale does nothing (no layout pass).
    func update(scale newScale: UIScale) {
        guard newScale != scale else {
            return
        }
        scale = newScale
        if laidOutSize != nil, !bottomPanel.isHidden, !mainPanel.isHidden {
            applyStoredPosition()
        }
    }

    /// Shows or hides the bottom pane. Hiding it while keyboard focus is inside it (the terminal) leaves the focus to
    /// the window, so no key goes to a hidden terminal (the tool window's key has asked the editor for focus first).
    func setBottomVisible(_ visible: Bool) {
        guard bottomPanel.isHidden == visible else {
            return
        }
        if !visible, let window = splitView.window, let responder = window.firstResponder as? NSView,
           responder.isDescendant(of: bottomPanel)
        {
            window.makeFirstResponder(nil)
        }
        isApplyingLayout = true
        bottomPanel.isHidden = !visible
        mainPanel.insets = visible ? Layout.shellMainPanelInsets : Layout.shellMainPanelAloneInsets
        splitView.adjustSubviews()
        isApplyingLayout = false
        if visible {
            positionDividerIfBothShown()
        }
    }

    /// Shows or hides the main pane (Maximize Terminal). Hiding it while keyboard focus is inside it (the editor)
    /// leaves the focus to the window; the terminal then asks for it. Showing it again puts the divider back at the
    /// stored panel height.
    func setMainVisible(_ visible: Bool) {
        guard mainPanel.isHidden == visible else {
            return
        }
        if !visible, let window = splitView.window, let responder = window.firstResponder as? NSView,
           responder.isDescendant(of: mainPanel)
        {
            window.makeFirstResponder(nil)
        }
        isApplyingLayout = true
        mainPanel.isHidden = !visible
        bottomPanel.insets = visible ? Layout.shellBottomPanelInsets : Layout.shellBottomPanelAloneInsets
        bottomPanel.dragBandHeight = visible ? 0 : titleRowHeight
        splitView.adjustSubviews()
        isApplyingLayout = false
        if visible {
            positionDividerIfBothShown()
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
        guard !isApplyingLayout, !bottomPanel.isHidden, !mainPanel.isHidden, let previousSize = laidOutSize else {
            // Programmatic change, a panel hidden (the terminal, or the editor while the terminal is maximized), or
            // not yet positioned from the stored size (`didLayout` does that).
            return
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

    /// After a pane is shown again: with both panes shown, the divider goes back to the stored panel height (now, or
    /// at the next layout pass when it was never positioned).
    private func positionDividerIfBothShown() {
        guard !bottomPanel.isHidden, !mainPanel.isHidden else {
            return
        }
        if laidOutSize == nil {
            splitView.needsLayout = true // Hidden since the window opened: the next pass positions it (`didLayout`).
        } else {
            applyStoredPosition()
            laidOutSize = splitView.bounds.size
        }
    }

    /// Allowed divider positions: the panel at least `Layout.bottomPanelMinHeight`, and as tall as the window allows
    /// while the main area keeps its minimum (no fixed panel maximum, brief 42 B).
    private var positionRange: ClosedRange<CGFloat> {
        let available = splitView.bounds.height - splitView.dividerThickness
        let lower = CGFloat(Layout.mainAreaMinHeight(at: scale))
        let upper = available - CGFloat(Layout.bottomPanelMinHeight)
        return lower ... max(lower, upper)
    }

    /// Sets the divider from the persisted size once, after the split view's first layout pass in a window
    /// with a real size. Called from `LayoutNotifyingSplitView.didLayout`.
    private func applyInitialLayoutIfNeeded() {
        guard laidOutSize == nil, !bottomPanel.isHidden, !mainPanel.isHidden, splitView.window != nil,
              !splitView.bounds.isEmpty
        else {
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
