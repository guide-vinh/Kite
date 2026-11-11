import CoreGraphics
@testable import Kite
import Testing

/// Where the main column goes with the sidebar hidden (brief 43 A7, `SidebarHiddenMainLayout`): with the collapsed
/// rail the panel's edge fell under the zoom button (`fgB-window-kiteSky-sidebar-hidden-*`). Pure cases; the hosted
/// frames are checked in `SidebarHiddenWindowButtonsGapTests`.
struct SidebarHiddenMainLayoutTests {
    /// The measured traffic lights: close at x 12, zoom ending at x 72.
    private let window = TitlebarGeometry(
        rowHeight: Layout.titlebarRowHeight,
        leadingInset: Layout.trafficLightsTrailingEdge + Layout.titlebarNameGap,
        buttonsLeadingEdge: Layout.trafficLightsLeadingEdge,
        buttonsTrailingEdge: Layout.trafficLightsTrailingEdge
    )

    @Test func withoutARailTheLightsSitOverThePanelAndTheBandStartsAfterThem() {
        let layout = SidebarHiddenMainLayout.resolve(window: window, contentLeadingEdge: 0)
        #expect(layout == SidebarHiddenMainLayout(panelShift: 0, tabBandInset: window.leadingInset))
    }

    @Test func theCollapsedRailMovesThePanelPastTheZoomButtonWithTheGap() {
        for railWidth: CGFloat in [52, 58.5, 65] { // The collapsed rail at Medium, Large and Extra Large.
            let layout = SidebarHiddenMainLayout.resolve(window: window, contentLeadingEdge: railWidth)
            let panelEdge = railWidth + Layout.panelGutter + layout.panelShift
            #expect(panelEdge - window.buttonsTrailingEdge == Layout.windowButtonsPanelGap, "rail \(railWidth)")
            #expect(layout.tabBandInset == 0)
        }
    }

    @Test func aPanelAlreadyPastTheLightsDoesNotMove() {
        let layout = SidebarHiddenMainLayout.resolve(window: window, contentLeadingEdge: 212) // The expanded rail.
        #expect(layout == SidebarHiddenMainLayout(panelShift: 0, tabBandInset: 0))
    }
}
