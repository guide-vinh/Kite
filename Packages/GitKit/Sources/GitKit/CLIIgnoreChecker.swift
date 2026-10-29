import CoreKit
import Foundation

/// `IgnoreChecking` backed by `git check-ignore -z --stdin`, run in batches from the repository root.
/// Each batch writes its repository-relative paths to stdin, each followed by NUL.
public struct CLIIgnoreChecker: IgnoreChecking {
    static let subcommand = "check-ignore"
    static let arguments = ["-z", "--stdin"]
    static let successExitCode: Int32 = 0
    /// `check-ignore` exits 1 when none of the paths is ignored.
    static let noneIgnoredExitCode: Int32 = 1
    /// Terminates every path on stdin and in the output (`-z`).
    static let separator: UInt8 = 0

    private let commands: GitCommandRunner
    private let maxPathsPerBatch: Int
    private let maxInputBytesPerBatch: Int

    public init(
        runner: any ProcessRunner,
        locator: any ExecutableLocating,
        environment: ShellEnvironment,
        loggerFactory: LoggerFactory
    ) {
        self.init(
            runner: runner, locator: locator, environment: environment, loggerFactory: loggerFactory,
            maxPathsPerBatch: GitKitLimits.checkIgnoreMaxPathsPerBatch,
            maxInputBytesPerBatch: GitKitLimits.checkIgnoreMaxInputBytesPerBatch
        )
    }

    /// Tests pass small limits to exercise batching.
    init(
        runner: any ProcessRunner,
        locator: any ExecutableLocating,
        environment: ShellEnvironment,
        loggerFactory: LoggerFactory,
        maxPathsPerBatch: Int,
        maxInputBytesPerBatch: Int
    ) {
        commands = GitCommandRunner(
            runner: runner, locator: locator, environment: environment,
            logger: loggerFactory.logger(for: .gitKit)
        )
        self.maxPathsPerBatch = maxPathsPerBatch
        self.maxInputBytesPerBatch = maxInputBytesPerBatch
    }

    public func ignoredPaths(_ paths: [URL], repositoryRoot: URL) async throws(GitError) -> Set<URL> {
        let table = RepositoryRelativePaths(paths, repositoryRoot: repositoryRoot)
        let batches = ArgumentBatcher.batches(
            table.relativePaths, maxCount: maxPathsPerBatch, maxBytes: maxInputBytesPerBatch
        )
        var ignored: Set<URL> = []
        for batch in batches {
            for relative in try await ignoredRelativePaths(batch, repositoryRoot: repositoryRoot) {
                guard let originals = table.originals[relative] else {
                    throw .parseFailed(detail: "check-ignore reported a path that was not sent")
                }
                ignored.formUnion(originals)
            }
        }
        return ignored
    }

    private func ignoredRelativePaths(_ batch: [String], repositoryRoot: URL) async throws(GitError) -> [String] {
        let result = try await commands.run(
            Self.subcommand, arguments: Self.arguments, in: repositoryRoot,
            standardInput: Self.input(batch), timeout: GitKitTiming.checkIgnoreTimeout
        )
        switch result.status {
        case .exited(Self.successExitCode):
            return try Self.paths(result.standardOutput)
        case .exited(Self.noneIgnoredExitCode):
            return []
        default:
            throw GitFailureClassifier.error(for: result)
        }
    }

    /// stdin for one batch: each path's UTF-8 bytes followed by NUL.
    static func input(_ batch: [String]) -> Data {
        var data = Data()
        for path in batch {
            data.append(contentsOf: path.utf8)
            data.append(separator)
        }
        return data
    }

    /// NUL-terminated, strict UTF-8 entries.
    static func paths(_ output: Data) throws(GitError) -> [String] {
        let bytes = [UInt8](output)
        guard let last = bytes.last else { return [] }
        guard last == separator else {
            throw .parseFailed(detail: "check-ignore output not NUL-terminated")
        }
        var paths: [String] = []
        for piece in bytes.dropLast().split(separator: separator, omittingEmptySubsequences: false) {
            guard !piece.isEmpty, let path = String(bytes: piece, encoding: .utf8) else {
                throw .parseFailed(detail: "check-ignore entry")
            }
            paths.append(path)
        }
        return paths
    }
}
