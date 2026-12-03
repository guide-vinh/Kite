import CoreGraphics

/// Where the Coordinator dashboard goes in the hub window (HUBV2), from the width the workspace and the panel share.
/// Pure (`HubDashboardPlacementTests`): shown, the panel takes the preferred width clamped to its bounds, narrowed so
/// the workspace keeps `workspaceMinimum`; when even the panel's minimum does not fit, it steps aside to a strip
/// (`isCollapsed`), from which it can be shown over the terminal, and comes back once the window is wide enough.
struct HubDashboardPlacement: Equatable, Sendable {
    /// The panel's width beside the workspace; 0 when hidden or collapsed.
    let panelWidth: CGFloat
    /// The window is too narrow for the panel beside the workspace.
    let isCollapsed: Bool

    init(
        availableWidth: CGFloat, preferredWidth: CGFloat, isShown: Bool,
        minimum: CGFloat = Layout.hubDashboardMinWidth, maximum: CGFloat = Layout.hubDashboardMaxWidth,
        workspaceMinimum: CGFloat = Layout.hubDashboardWorkspaceMinWidth
    ) {
        guard isShown else {
            panelWidth = 0
            isCollapsed = false
            return
        }
        let room = availableWidth - workspaceMinimum
        guard room >= minimum else {
            panelWidth = 0
            isCollapsed = true
            return
        }
        panelWidth = min(min(max(preferredWidth, minimum), maximum), room)
        isCollapsed = false
    }

    /// The width a drag asks for, clamped to the panel's bounds.
    static func clamped(_ width: CGFloat) -> CGFloat {
        min(max(width, Layout.hubDashboardMinWidth), Layout.hubDashboardMaxWidth)
    }
}
