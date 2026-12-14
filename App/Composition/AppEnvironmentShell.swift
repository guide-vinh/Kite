import CoreKit
import ProcessKit

/// The process runner, the login-shell environment and the services every workspace shares, with the agent session
/// readers and Chat built over them (`AppEnvironment+Assembly`, `shellParts`).
@MainActor
struct AppEnvironmentShell {
    let runner: FoundationProcessRunner
    let loader: ShellEnvironmentLoader
    let trust: RepositoryTrustViewModel
    /// The workspace services, their command history, Chat and project icons set.
    let services: WorkspaceServices
    let facts: any AgentSessionFactsReading
    let locator: any ClaudeSessionLocating
    let chatViews: ChatViewModelFactory
    let chatSettings: ChatSettingsViewModel
    let icons: ProjectIconStore
}
