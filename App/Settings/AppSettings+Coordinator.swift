import CoreKit
import Foundation

/// The coordinator's settings (step 52, HUBINTRO, HUBV2): its introduction, the hub window's dashboard and hint.
extension AppSettings {
    /// Whether the coordinator was started from its introduction once (HUBINTRO): until then Window → Coordinator, its
    /// shortcut and the rail's tile show what it is and what Start does first (`CoordinatorIntroViewModel`).
    static let coordinatorIntroduced = SettingsKey<Bool>(name: "coordinator.hasIntroduced", defaultValue: false)
    /// The hub folders (canonical, as `Project.url`) whose window hides the Coordinator dashboard (HUBV2): added on
    /// hide, removed on show; shown by default.
    static let coordinatorDashboardHiddenHubs = SettingsKey<[URL]>(
        name: "coordinator.dashboardHidden", defaultValue: []
    )
    /// The Coordinator dashboard's width after the user dragged it (HUBV2).
    static let coordinatorDashboardWidth = SettingsKey<Double>(
        name: "coordinator.dashboardWidth", defaultValue: Layout.hubDashboardDefaultWidth
    )
    /// Whether the hub window's "Try: …" hint was dismissed (HUBINTRO): then it is never shown again.
    static let coordinatorHubHintDismissed = SettingsKey<Bool>(
        name: "coordinator.hubHintDismissed", defaultValue: false
    )
}
