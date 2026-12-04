/// What Window → Coordinator Dashboard did (`HubDashboardViewModel.dashboardKey(from:)`).
enum HubDashboardKeyOutcome: Equatable {
    /// In the hub's window: the panel was shown or hidden.
    case toggled
    /// Outside it: the panel is set to show in the hub's window; the Coordinator should come forward.
    case openCoordinator
}
