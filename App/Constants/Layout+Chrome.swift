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
    /// The title bar's height with no toolbar (Welcome, Settings), measured the same way: 32. A fixed-size window
    /// whose content runs under its transparent title bar sizes its SwiftUI frame this much shorter than the window
    /// (the hosting view adds the title bar's safe area), so the whole window is the design size.
    static let titlebarHeightWithoutToolbar: CGFloat = 32

    /// The SwiftUI frame of a fixed-size window with no toolbar whose content ignores the safe area: `height` minus the
    /// title bar.
    static func contentFrameHeight(windowHeight height: CGFloat) -> CGFloat {
        height - titlebarHeightWithoutToolbar
    }

    /// Right edge (window x) of the zoom button in that window: 72 (buttons 14 pt wide at x 12, 35, 58;
    /// centre y 20), measured with `standardWindowButton(.zoomButton)` converted to window coordinates.
    static let trafficLightsTrailingEdge: CGFloat = 72
    /// Left edge (window x) of the close button, measured the same way.
    static let trafficLightsLeadingEdge: CGFloat = 12
    /// Gap between the zoom button and the project name in the sidebar's top row.
    static let titlebarNameGap: CGFloat = 12
    /// The least gap between the zoom button and a floating panel that starts after the traffic lights (sidebar hidden,
    /// rail shown: `SidebarHiddenMainLayout`): the gap the title row keeps after the zoom button elsewhere, wider than
    /// the 9 pt between the buttons themselves.
    static let windowButtonsPanelGap: CGFloat = titlebarNameGap

    // MARK: Sidebar top row

    /// Space between the view-options button and the sidebar's trailing edge.
    static let sidebarHeaderTrailingInset: ScalableLength = 10
}
