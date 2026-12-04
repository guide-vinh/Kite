import CoreKit

/// What a workspace's Chat panes need from the composition root (CHATVIEW, `AppEnvironment+Chat`): the factory of
/// each tab's Chat view model, the session facts reader the panes poll while a Chat is open (Lead note a), and the
/// app's one Chat settings model.
struct WorkspaceChatServices: Sendable {
    let views: ChatViewModelFactory
    let facts: any AgentSessionFactsReading
    let settings: ChatSettingsViewModel
    /// Where the composer writes pasted images before sending their paths (CHATIMAGE).
    let composerImages: any ChatImageStoring
    /// The poll's interval and sleep; replaced in tests.
    var pollInterval: Duration = Timing.chatFactsPollInterval
    var sleep: @Sendable (Duration) async throws -> Void = { try await Task.sleep(for: $0) }
    /// The composer's waits (the pause before Return, the "sending…" timeout, CHATSEND); replaced in tests.
    var composerSleep: @Sendable (Duration) async throws -> Void = { try await Task.sleep(for: $0) }
}
