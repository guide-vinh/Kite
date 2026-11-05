import Observation

/// Which Settings tab is shown, and which control should take focus: one instance for the app (`AppEnvironment`).
/// `SettingsView` shows `selectedTab`; Search Everywhere's Settings rows call `show(_:)`, and the control marked with
/// `.settingsControl(_:)` takes the focus request once its tab is on screen.
@MainActor
@Observable
final class SettingsNavigationViewModel {
    var selectedTab: SettingsTab

    /// The control that should take keyboard focus, until it does (`takeFocusRequest(for:)`).
    private(set) var pendingFocus: SettingsControl?
    /// Grows with each `show(_:)`, so asking for the same control again is a new change the views see.
    private(set) var focusRequestCount = 0

    init(selectedTab: SettingsTab = .general) {
        self.selectedTab = selectedTab
    }

    /// Shows `control`'s tab and asks the control to take focus.
    func show(_ control: SettingsControl) {
        selectedTab = control.tab
        pendingFocus = control
        focusRequestCount += 1
    }

    /// `true` once for the control asked for by the latest `show(_:)`.
    func takeFocusRequest(for control: SettingsControl) -> Bool {
        guard pendingFocus == control else {
            return false
        }
        pendingFocus = nil
        return true
    }
}
