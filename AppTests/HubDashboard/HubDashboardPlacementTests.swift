import CoreGraphics
@testable import Kite
import Testing

/// HUBV2: the panel's width beside the workspace, and its strip when the window is too narrow.
struct HubDashboardPlacementTests {
    @Test func hiddenTakesNoRoom() {
        let placement = HubDashboardPlacement(availableWidth: 2000, preferredWidth: 400, isShown: false)
        #expect(placement == HubDashboardPlacement(availableWidth: 0, preferredWidth: 0, isShown: false))
        #expect(placement.panelWidth == 0 && !placement.isCollapsed)
    }

    @Test func wideWindowsGetThePreferredWidthClamped() {
        #expect(HubDashboardPlacement(availableWidth: 2000, preferredWidth: 400, isShown: true).panelWidth == 400)
        #expect(HubDashboardPlacement(availableWidth: 2000, preferredWidth: 10, isShown: true).panelWidth
            == Layout.hubDashboardMinWidth)
        #expect(HubDashboardPlacement(availableWidth: 2000, preferredWidth: 9000, isShown: true).panelWidth
            == Layout.hubDashboardMaxWidth)
    }

    @Test func theWorkspaceKeepsItsMinimum() {
        let width = Layout.hubDashboardWorkspaceMinWidth + Layout.hubDashboardMinWidth + 20
        let placement = HubDashboardPlacement(availableWidth: width, preferredWidth: 500, isShown: true)
        #expect(placement.panelWidth == Layout.hubDashboardMinWidth + 20)
        #expect(!placement.isCollapsed)
    }

    @Test func tooNarrowCollapsesToTheStrip() {
        let width = Layout.hubDashboardWorkspaceMinWidth + Layout.hubDashboardMinWidth - 1
        let placement = HubDashboardPlacement(availableWidth: width, preferredWidth: 400, isShown: true)
        #expect(placement.panelWidth == 0)
        #expect(placement.isCollapsed)
    }
}
