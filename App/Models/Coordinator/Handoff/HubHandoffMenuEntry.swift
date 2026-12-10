/// Send to Coordinator… as a context menu shows it (G9): disabled with its short reason as visible text under it and
/// the full reason as the item's help, or enabled with its action.
struct HubHandoffMenuEntry {
    /// Why it is disabled, in full (`HubHandoffUnavailableReason.text()`); `nil`: enabled.
    let reason: String?
    /// Why it is disabled, as the menu's line under the item (`HubHandoffUnavailableReason.menuLine()`); `nil`:
    /// enabled.
    let menuLine: String?
    let action: @MainActor () -> Void

    var isEnabled: Bool {
        reason == nil
    }
}
