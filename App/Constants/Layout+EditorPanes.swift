import CoreGraphics

/// The editor area's two panes (SPLIT, ADR 2026-12-04 editor-split-panes): the divider, the focused pane's mark and the
/// edge drop zones of a tab drag.
extension Layout {
    /// The narrowest a pane may be dragged (an editor chip at its minimum width, its band's buttons and some text); in
    /// an area too narrow for two, both panes take half (`EditorPaneLayout.primaryWidth`).
    static let editorPaneMinWidth: ScalableLength = 280
    /// The divider's drag area, centred on its hairline (as the dashboard's resize strip).
    static let editorPaneDividerHitWidth: CGFloat = 8
    /// The divider's share step for VoiceOver's increment / decrement.
    static let editorPaneResizeStep = 0.05
    /// The accent line under the focused pane's tab band while split.
    static let editorPaneFocusMarkHeight: CGFloat = 2
    /// The edge drop zones' share of the editor area's width during a tab drag (each side) …
    static let editorEdgeDropZoneFraction = 0.25
    /// … and their least width.
    static let editorEdgeDropZoneMinWidth: ScalableLength = 64
    /// The drop highlight's inset from the half (or pane) it covers.
    static let editorEdgeDropHighlightInset: CGFloat = 6
    /// The drop highlight's border width.
    static let editorEdgeDropHighlightStroke: CGFloat = 2
    /// The drop highlight's fill: the accent at this opacity.
    static let editorEdgeDropHighlightFillOpacity = 0.16
}
