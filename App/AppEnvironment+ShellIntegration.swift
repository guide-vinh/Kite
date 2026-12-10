import Foundation
import os
import TerminalKit

extension AppEnvironment {
    /// The shell integration installer of this app run (FR-TERM-19): into `Application Support/<bundle id>/
    /// ShellIntegration/zsh`. `nil` under tests (nothing is written to the user's folders) or when the folder is
    /// unknown; new tabs then start without shell integration.
    static func shellIntegrationPreparer(
        bundle: Bundle,
        isUnderTest: Bool,
        logger: Logger
    ) -> ShellIntegrationPreparer? {
        guard !isUnderTest else {
            return nil
        }
        let applicationSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
        guard let folder = ShellIntegrationPreparer.wrapperFolder(
            bundleIdentifier: bundle.bundleIdentifier, applicationSupport: applicationSupport
        ) else {
            logger.error("Shell integration is off for this run: no Application Support folder for the app")
            return nil
        }
        return ShellIntegrationPreparer(installer: ShellIntegrationInstaller(), folder: folder, logger: logger)
    }
}
