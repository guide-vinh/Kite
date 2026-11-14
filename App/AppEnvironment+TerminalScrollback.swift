import CoreKit
import Foundation
import os
import TerminalKit

extension AppEnvironment {
    private static let scrollbackFolderName = "Scrollback"

    /// Where the terminal tabs' output is saved for the next launch (FR-TERM-25): `Application Support/<bundle id>/
    /// Scrollback`. `nil` under tests (nothing is written to the user's folders) or when the folder is unknown; tabs
    /// then come back without their output.
    static func terminalScrollbackStore(
        bundle: Bundle,
        isUnderTest: Bool,
        logger: Logger
    ) -> (any TerminalScrollbackStoring)? {
        guard !isUnderTest else {
            return nil
        }
        let applicationSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
        guard let folder = scrollbackFolder(
            bundleIdentifier: bundle.bundleIdentifier, applicationSupport: applicationSupport
        ) else {
            logger.error("Terminal output is not saved this run: no Application Support folder for the app")
            return nil
        }
        return TerminalScrollbackStore(folder: folder, maxFileBytes: Limits.maxRestoredScrollbackBytes)
    }

    /// `Application Support/<bundle id>/Scrollback`, or `nil` when either is unknown.
    static func scrollbackFolder(bundleIdentifier: String?, applicationSupport: URL?) -> URL? {
        guard let bundleIdentifier, !bundleIdentifier.isEmpty, let applicationSupport else {
            return nil
        }
        return applicationSupport
            .appending(path: bundleIdentifier, directoryHint: .isDirectory)
            .appending(path: scrollbackFolderName, directoryHint: .isDirectory)
    }
}
