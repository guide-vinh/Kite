import CoreKit
import Foundation
import os

/// Installs the zsh shell integration once per app run, during the environment-ready step (FR-TERM-03, FR-TERM-19):
/// into `Application Support/<bundle id>/ShellIntegration/zsh`. A failure is logged and this run has no shell
/// integration (`nil`); terminals still start.
struct ShellIntegrationPreparer: Sendable {
    private static let integrationFolderName = "ShellIntegration"
    private static let zshFolderName = "zsh"

    let installer: any ShellIntegrationInstalling
    let folder: URL
    let logger: Logger

    /// The setup new tabs start zsh with, or `nil` when the install failed (logged; only a folder name is shown).
    func prepare() async -> ShellIntegrationSetup? {
        do {
            return try await installer.install(into: folder)
        } catch {
            logger.error("Shell integration is off for this run: \(error.localizedDescription, privacy: .public)")
            return nil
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
