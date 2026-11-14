import CoreKit
import Foundation
import os
import TerminalKit

/// The command history of the composition root (brief 49 Peer 2, FR-TERM-20).
extension AppEnvironment {
    /// The folder of the history files under Application Support.
    static let commandHistoryFolderName = "CommandHistory"

    /// The history in `Application Support/<bundle id>/CommandHistory/`. `nil` under tests (nothing is written to the
    /// user's folders) or when the folder is unknown: nothing is remembered in this run.
    static func commandHistoryStore(
        bundle: Bundle,
        isUnderTest: Bool,
        loggerFactory: LoggerFactory,
        logger: Logger
    ) -> (any CommandHistoryStore)? {
        guard !isUnderTest else {
            return nil
        }
        let applicationSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
        guard let folder = commandHistoryFolder(
            bundleIdentifier: bundle.bundleIdentifier, applicationSupport: applicationSupport
        ) else {
            logger.error("Command history is off for this run: no Application Support folder for the app")
            return nil
        }
        return FileCommandHistoryStore(folder: folder, loggerFactory: loggerFactory)
    }

    static func commandHistoryFolder(bundleIdentifier: String?, applicationSupport: URL?) -> URL? {
        guard let bundleIdentifier, !bundleIdentifier.isEmpty, let applicationSupport else {
            return nil
        }
        return applicationSupport
            .appending(path: bundleIdentifier, directoryHint: .isDirectory)
            .appending(path: commandHistoryFolderName, directoryHint: .isDirectory)
    }

    /// What the app writes before it quits: the history's unsaved commands.
    static func flushBeforeQuit(_ store: (any CommandHistoryStore)?) -> (@MainActor () async -> Void)? {
        guard let store else {
            return nil
        }
        return {
            await store.flush()
        }
    }
}
