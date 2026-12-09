import SwiftUI

/// Puts the Coordinator dashboard beside `content` (the workspace's split view) in the hub's window (HUBV2), as a
/// floating panel in the shell's gutter, with its resize edge. Another project's window gets `content` alone.
/// Placement is `HubDashboardPlacement`: when the window is too narrow the panel steps aside to a strip whose button
/// shows it over the terminal until Hide (or the window is wide enough again). Showing and hiding are instant (no
/// motion, with or without Reduce Motion): the terminal beside it reflows once.
struct HubDashboardHost<Content: View>: View {
    let project: URL
    @ViewBuilder let content: Content
    @Environment(\.hubDashboard) private var dashboard
    @State private var showsOver = false

    var body: some View {
        if let dashboard, dashboard.isHub(project) {
            GeometryReader { geometry in
                let placement = HubDashboardPlacement(
                    availableWidth: geometry.size.width, preferredWidth: dashboard.preferredWidth,
                    isShown: dashboard.isShown(in: project)
                )
                HStack(spacing: 0) {
                    content
                        .frame(maxWidth: .infinity)
                    if placement.panelWidth > 0 {
                        panel(dashboard, width: placement.panelWidth)
                    } else if placement.isCollapsed {
                        HubDashboardStrip(snapshot: dashboard.snapshot) { showsOver.toggle() }
                    }
                }
                .overlay(alignment: .trailing) {
                    if placement.isCollapsed, showsOver {
                        HubDashboardPanel(dashboard: dashboard) { showsOver = false }
                            .frame(width: min(Layout.hubDashboardMinWidth, geometry.size.width - Layout.panelGutter))
                            .padding(Layout.panelGutter)
                    }
                }
                .onChange(of: placement.isCollapsed) { _, collapsed in
                    if !collapsed {
                        showsOver = false
                    }
                }
            }
            .ignoresSafeArea(edges: .top)
        } else {
            content
        }
    }

    private func panel(_ dashboard: HubDashboardViewModel, width: CGFloat) -> some View {
        HubDashboardPanel(dashboard: dashboard) { dashboard.toggle(in: project) }
            .frame(width: width)
            .overlay(alignment: .leading) {
                HubDashboardResizeHandle(dashboard: dashboard)
                    .offset(x: -(Layout.panelGutter + Layout.hubDashboardResizeHandleWidth) / 2)
            }
            .padding([.top, .bottom, .trailing], Layout.panelGutter)
    }
}
