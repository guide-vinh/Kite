import Foundation

/// Sets up a coordinator hub folder from the app's template (step 52; `FileManagerHubTemplateWriter`, a fake in tests).
protocol HubTemplateWriting: Sendable {
    /// Whether `hub` still needs the template: it has no `CLAUDE.md`.
    func needsSetup(_ hub: URL) async -> Bool
    /// Writes every template file that does not exist yet (an existing file is never overwritten) and returns the
    /// destination paths written, relative to `hub`.
    func writeTemplate(into hub: URL) async throws(HubTemplateError) -> [String]
}
