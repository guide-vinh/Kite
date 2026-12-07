import ClaudeStatusLine
import CoreKit
import CryptoKit
import Foundation
import os

/// Writes the `claude --settings` file through which a session's status line also records the account's usage (ADR
/// 2026-12-07 claude-status-line-recorder). Into Kite's own folder only, never under `~/.claude`.
///
/// A file is named by its content: the same status line gives the same file for every session, and a file a running
/// session was started with never changes or goes away.
public actor ClaudeStatusLineLauncher: ClaudeLaunchSettingsProviding {
    /// The folder of the usage records inside `folder`.
    public static let recordsFolderName = "usage"
    private static let nameBytes = 6
    private static let fileExtension = "json"
    private static let filePermissions = 0o600

    private let folder: URL
    private let recorder: URL
    private let checks: ClaudeLaunchChecks
    private let homeDirectory: URL
    private let isWanted: @Sendable () async -> Bool
    private let logger: Logger
    /// The environment whose checks passed. A "no" is asked again at the next session (Claude Code may be updated).
    private var passedEnvironment: ShellEnvironment?

    /// - Parameters:
    ///   - folder: Kite's folder for the settings files and the records.
    ///   - recorder: the helper in this app's bundle.
    ///   - isWanted: whether anything shows the usage (the menu bar icon is on).
    public init(
        folder: URL, recorder: URL, runner: any ProcessRunner, locator: any ExecutableLocating, homeDirectory: URL,
        logger: Logger, isWanted: @escaping @Sendable () async -> Bool
    ) {
        self.folder = folder
        self.recorder = recorder
        checks = ClaudeLaunchChecks(runner: runner, locator: locator, recorder: recorder)
        self.homeDirectory = homeDirectory
        self.logger = logger
        self.isWanted = isWanted
    }

    public static func recordsFolder(in folder: URL) -> URL {
        folder.appending(path: recordsFolderName, directoryHint: .isDirectory)
    }

    public func settingsFile(folder project: URL, in environment: ShellEnvironment) async -> URL? {
        guard await isWanted() else {
            return nil
        }
        let config = AgentConfigDirectories(environment: environment.variables, homeDirectory: homeDirectory).claude
        let files = StatusLineSettingsFiles(project: project, configDirectory: config, homeDirectory: homeDirectory)
        let user: StatusLineConfiguration?
        switch StatusLineResolver.resolve(files) {
        case .notConfigured: user = nil
        case let .configured(configuration): user = configuration
        case .unreadable:
            logger.info("Claude Code starts without the usage recorder: its settings could not be read")
            return nil
        }
        guard await passesChecks(in: environment) else {
            logger.info("Claude Code starts without the usage recorder: a check did not pass")
            return nil
        }
        do {
            return try write(user)
        } catch {
            logger.error("Claude Code starts without the usage recorder: its settings file could not be written")
            return nil
        }
    }

    private func passesChecks(in environment: ShellEnvironment) async -> Bool {
        if passedEnvironment == environment {
            return true
        }
        guard await checks.pass(in: environment) else {
            return false
        }
        passedEnvironment = environment
        return true
    }

    private func write(_ user: StatusLineConfiguration?) throws -> URL {
        let records = Self.recordsFolder(in: folder)
        try FileManager.default.createDirectory(at: records, withIntermediateDirectories: true)
        let data = try StatusLineSessionSettings(recorder: recorder, records: records, user: user).data()
        let name = SHA256.hash(data: data).prefix(Self.nameBytes).map { byte in
            let digits = String(byte, radix: 16)
            return digits.count == 1 ? "0" + digits : digits
        }.joined()
        let file = folder.appending(path: name).appendingPathExtension(Self.fileExtension)
        let path = file.path(percentEncoded: false)
        if FileManager.default.contents(atPath: path) != data {
            try data.write(to: file, options: .atomic)
            try FileManager.default.setAttributes([.posixPermissions: Self.filePermissions], ofItemAtPath: path)
        }
        return file
    }
}
