import CoreKit
import Foundation
import os

/// Installs the zsh shell integration once per app run, during the environment-ready step (FR-TERM-03, FR-TERM-19):
/// into `Application Support/<bundle id>/ShellIntegration/zsh`. A failure is logged and kept: this run has no shell
/// integration, terminals still start, and the UI shows the error (brief 49 fix round 2, S2).
struct ShellIntegrationPreparer: Sendable {
    private static let integrationFolderName = "ShellIntegration"
    private static let zshFolderName = "zsh"

    let installer: any ShellIntegrationInstalling
    let folder: URL
    let logger: Logger

    /// The setup new tabs start zsh with, or the install's error (logged; only a folder name is shown).
    func prepare() async -> Result<ShellIntegrationSetup, ShellIntegrationError> {
        do {
            return try await .success(installer.install(into: folder))
        } catch {
            logger.error("Shell integration is off for this run: \(error.localizedDescription, privacy: .public)")
            return .failure(error)
        }
    }

    /// `Application Support/<bundle id>/ShellIntegration/zsh` for the user, or `nil` when either is unknown.
    static func wrapperFolder(bundleIdentifier: String?, applicationSupport: URL?) -> URL? {
        guard let bundleIdentifier, !bundleIdentifier.isEmpty, let applicationSupport else {
            return nil
        }
        return applicationSupport
            .appending(path: bundleIdentifier, directoryHint: .isDirectory)
            .appending(path: integrationFolderName, directoryHint: .isDirectory)
            .appending(path: zshFolderName, directoryHint: .isDirectory)
    }
}
