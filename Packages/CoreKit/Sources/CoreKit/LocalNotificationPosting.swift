/// The system's local notification centre (step 50 W4): permission, posting, removal and the click. Local only: no
/// network. The real one lives in the App target; tests use a fake.
@MainActor
public protocol LocalNotificationPosting: AnyObject {
    /// What macOS allows right now; never asks.
    func authorizationStatus() async -> LocalNotificationAuthorization
    /// Asks the user once (macOS shows its question only while `.notDetermined`), then returns the answer.
    func requestAuthorization() async throws(LocalNotificationError) -> LocalNotificationAuthorization
    /// Shows `request` (replacing a shown one with the same identifier).
    func post(_ request: LocalNotificationRequest) async throws(LocalNotificationError)
    /// Removes the shown and pending notifications with these identifiers.
    func removeNotifications(identifiers: [String])
    /// Called on the main actor with a notification's `userInfo` when the user clicks it.
    func setResponseHandler(_ handler: @escaping @MainActor ([String: String]) -> Void)
}
