import CoreKit
import Foundation

/// `RepositoryCodeInspecting` with one `git rev-parse` and one `git config --get-regexp` (both run with Kite's
/// defaults: no hooks, no fsmonitor; neither runs a filter) and a listing of the hooks folder. Runs none of what it
/// finds.
public struct CLIRepositoryCodeInspector: RepositoryCodeInspecting {
    static let revParseSubcommand = "rev-parse"
    static let locationArguments = ["--path-format=absolute", "--show-toplevel", "--git-common-dir"]
    static let locationLineCount = 2
    static let lineTerminator = UInt8(ascii: "\n")
    static let configSubcommand = "config"
    static let hooksFolderName = "hooks"

    private let commands: GitCommandRunner
    private let home: URL

    /// - Parameter home: the folder `~/` in a `core.hooksPath` stands for (the user's home; tests pass their own).
    public init(
        runner: any ProcessRunner,
        locator: any ExecutableLocating,
        environment: ShellEnvironment,
        loggerFactory: LoggerFactory,
        home: URL = FileManager.default.homeDirectoryForCurrentUser
    ) {
        commands = GitCommandRunner(
            runner: runner, locator: locator, environment: environment, logger: loggerFactory.logger(for: .gitKit)
        )
        self.home = home
    }

    public func repositoryCode(in repository: URL) async throws(GitError) -> RepositoryCodeReport {
        let (root, commonFolder) = try await location(of: repository)
        let config = try await configuredCode(in: root)
        var items: [RepositoryCodeItem] = []
        let hooksFolder: URL?
        switch config.hooks {
        case .standard:
            hooksFolder = commonFolder.appending(path: Self.hooksFolderName, directoryHint: .isDirectory)
        case .user:
            hooksFolder = nil
        case let .repository(value):
            items.append(RepositoryCodeItem(kind: .hooksPath, name: RepositoryCodeConfig.hooksPathKey, value: value))
            hooksFolder = RepositoryHookFiles.folder(forHooksPath: value, root: root, home: home)
        }
        if let hooksFolder {
            items += RepositoryHookFiles.executables(in: hooksFolder).map { name in
                let file = hooksFolder.appending(path: name, directoryHint: .notDirectory)
                return RepositoryCodeItem(kind: .hook, name: name, contentDigest: RepositoryHookFiles.digest(of: file))
            }
        }
        if items.count == 1, items.first?.kind == .hooksPath {
            items = [] // A repository-set hooks folder with nothing git would run in it.
        }
        return RepositoryCodeReport(
            repositoryID: commonFolder.standardizedFileURL.path(percentEncoded: false),
            items: items + config.commands
        )
    }

    private func location(of repository: URL) async throws(GitError) -> (root: URL, commonFolder: URL) {
        let result = try await commands.run(
            Self.revParseSubcommand, arguments: Self.locationArguments, in: repository,
            timeout: GitKitTiming.repositoryProbeTimeout
        )
        guard result.succeeded else { throw GitFailureClassifier.error(for: result) }
        let bytes = [UInt8](result.standardOutput)
        guard bytes.last == Self.lineTerminator else { throw .parseFailed(detail: "rev-parse output") }
        let lines = bytes.dropLast().split(separator: Self.lineTerminator, omittingEmptySubsequences: false)
            .compactMap { String(bytes: $0, encoding: .utf8) }
        guard lines.count == Self.locationLineCount, lines.allSatisfy({ !$0.isEmpty }) else {
            throw .parseFailed(detail: "rev-parse lines")
        }
        return (
            URL(filePath: lines[0], directoryHint: .isDirectory),
            URL(filePath: lines[1], directoryHint: .isDirectory)
        )
    }

    private func configuredCode(in root: URL) async throws(GitError) -> RepositoryCodeConfig.Parsed {
        let result = try await commands.run(
            Self.configSubcommand, arguments: RepositoryCodeConfig.arguments, in: root,
            timeout: GitKitTiming.configTimeout
        )
        if result.status == .exited(RepositoryFilterGuard.noMatchExitCode), result.standardOutput.isEmpty {
            return RepositoryCodeConfig.Parsed(commands: [], hooks: .standard)
        }
        guard result.succeeded else { throw GitFailureClassifier.error(for: result) }
        return try RepositoryCodeConfig.parse([UInt8](result.standardOutput))
    }
}
