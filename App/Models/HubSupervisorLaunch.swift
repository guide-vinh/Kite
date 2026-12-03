import Foundation

/// How Start Supervisor starts a project's Supervisor (HUBV2, Supervisor decision 2026-12-03): New AI Session in the
/// project's folder, under the `session name` of `projects.md` when it lists one (the Coordinator messages the
/// Supervisor by that name) and with the agent it lists; otherwise New AI Session's own rules (the folder's session
/// name, the last-used agent).
struct HubSupervisorLaunch: Sendable, Equatable {
    let folder: URL
    /// The session name `projects.md` lists; `nil`: the folder-name rule (`ClaudeSessionName`).
    var sessionName: String?
    /// The agent `projects.md` lists; `nil`: the last-used agent.
    var agent: AIAgentChoice?
}
