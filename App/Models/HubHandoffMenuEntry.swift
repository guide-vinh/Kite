/// Send to Coordinator… as a context menu shows it (G9): disabled with its reason as visible text under it, or enabled
/// with its action.
struct HubHandoffMenuEntry {
    /// Why it is disabled (`HubHandoffUnavailableReason.text()`); `nil`: enabled.
    let reason: String?
    let action: @MainActor () -> Void

    var isEnabled: Bool {
        reason == nil
    }
}
