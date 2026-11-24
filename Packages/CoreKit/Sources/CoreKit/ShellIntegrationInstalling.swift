import Foundation

/// Installs the shell integration scripts once per app run (FR-TERM-19); TerminalKit's `ShellIntegrationInstaller`.
public protocol ShellIntegrationInstalling: Sendable {
    /// Writes the wrapper files into `folder` (created when missing) and returns the setup sessions start zsh with.
    func install(into folder: URL) async throws(ShellIntegrationError) -> ShellIntegrationSetup
}
