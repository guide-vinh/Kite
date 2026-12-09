/// What every window's Search Everywhere shares (one instance for the app, `AppEnvironment`): the main menu's actions,
/// the Settings navigation, and the actions run from Search Everywhere during this app run (in memory [design choice]:
/// like IntelliJ's recent actions, not persisted), most recent first.
@MainActor
final class SearchEverywhereContext {
    let actions: any MenuActionProviding
    let settingsNavigation: SettingsNavigationViewModel
    /// Title paths of the actions run, most recent first, at most `Limits.searchEverywhereRecentActions`.
    private(set) var recentActions: [[String]] = []

    init(actions: any MenuActionProviding, settingsNavigation: SettingsNavigationViewModel) {
        self.actions = actions
        self.settingsNavigation = settingsNavigation
    }

    /// Runs `entry`'s menu item; a run is remembered as recent.
    @discardableResult
    func run(_ entry: MenuActionEntry) -> Bool {
        guard actions.perform(entry) else {
            return false
        }
        recentActions = Array(([entry.path] + recentActions.filter { $0 != entry.path })
            .prefix(Limits.searchEverywhereRecentActions))
        return true
    }
}
