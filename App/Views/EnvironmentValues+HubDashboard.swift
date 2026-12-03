import SwiftUI

extension EnvironmentValues {
    /// The app's Coordinator dashboard (HUBV2), set on every project window; only the hub's window shows it. `nil`
    /// (renders, most tests): no panel.
    @Entry var hubDashboard: HubDashboardViewModel?
}
