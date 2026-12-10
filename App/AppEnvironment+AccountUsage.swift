import CoreKit
import Foundation
import os
import ProcessKit

/// The account usage in the composition root: the readers, and the status line recorder Claude Code sessions start with
/// (ADR 2026-12-07 claude-status-line-recorder).
extension AppEnvironment {
    /// The folder under `Application Support/<bundle id>` of the sessions' settings files and the usage records.
    static let statusLineFolderName = "StatusLine"
    /// The recorder's name in the app's `Contents/Helpers` (project.yml, KiteStatusLine).
    static let statusLineRecorderName = "kite-statusline"
    private static let helpersFolder = "Contents/Helpers"

    /// `nil` under tests (nothing is read from or written to the user's folders).
    static func accountUsageReader(
        bundle: Bundle, isUnderTest: Bool, facts: any AgentSessionFactsReading
    ) -> (any AccountUsageReading)? {
        guard !isUnderTest, let sessions = facts as? AgentSessionFactsReader else {
            return nil
        }
        let records = statusLineFolder(bundle: bundle).map(ClaudeStatusLineLauncher.recordsFolder)
        return AccountUsageReader(records: records, sessions: sessions)
    }

    /// `nil` under tests, or when the app has no folder: every session then starts with the plain line.
    static func claudeLaunchSettings(
        bundle: Bundle, isUnderTest: Bool, runner: any ProcessRunner, store: any SettingsStore, logger: Logger
    ) -> (any ClaudeLaunchSettingsProviding)? {
        guard !isUnderTest, let folder = statusLineFolder(bundle: bundle) else {
            return nil
        }
        return ClaudeStatusLineLauncher(
            folder: folder, recorder: statusLineRecorder(in: bundle.bundleURL), runner: runner,
            locator: PathExecutableLocator(), homeDirectory: FileManager.default.homeDirectoryForCurrentUser,
            logger: logger
        ) { @MainActor in store.value(for: AppSettings.menuBarShowsSessions) }
    }

    /// Read from the bundle at each launch, so an update or a moved app gives new sessions the new path.
    static func statusLineRecorder(in app: URL) -> URL {
        app.appending(path: helpersFolder).appending(path: statusLineRecorderName)
    }

    private static func statusLineFolder(bundle: Bundle) -> URL? {
        guard let identifier = bundle.bundleIdentifier, !identifier.isEmpty,
              let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
        else {
            return nil
        }
        return support.appending(path: identifier, directoryHint: .isDirectory)
            .appending(path: statusLineFolderName, directoryHint: .isDirectory)
    }
}
