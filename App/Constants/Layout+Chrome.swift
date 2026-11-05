import SwiftUI

/// Window chrome tokens (round 3, Option A: no title band): the traffic-light row and the sidebar's top row.
extension Layout {
    // MARK: Traffic-light row

    /// Height of the title-bar row that holds the traffic lights: the sidebar's top row and the main column's top row
    /// (editor tab strip or drag strip) use it until the real window reports its own (`TitlebarGeometry`).
    ///
    /// Measured on macOS 27.0.1 (2026-10-29) in a real `NSWindow` (`.titled`, `.fullSizeContentView`, hidden
    /// transparent title, empty `NSToolbar`, `toolbarStyle = .unifiedCompact`):
    /// `contentView.bounds.height − contentLayoutRect.height` = 40 (`.unified` 52, no toolbar 32).
    /// The design mock's 38 differs, so the measured value is used.
    static let titlebarRowHeight: CGFloat = 40
    /// Right edge (window x) of the zoom button in that window: 72 (buttons 14 pt wide at x 12, 35, 58;
    /// centre y 20), measured with `standardWindowButton(.zoomButton)` converted to window coordinates.
    static let trafficLightsTrailingEdge: CGFloat = 72
    /// Gap between the zoom button and the project name in the sidebar's top row.
    static let titlebarNameGap: CGFloat = 12

    // MARK: Sidebar top row

    /// Width and height of the view-options button in the sidebar's top row.
    static let viewOptionsButtonSize: CGFloat = 24
    /// Space between the view-options button and the sidebar's trailing edge.
    static let sidebarHeaderTrailingInset: CGFloat = 10
}
