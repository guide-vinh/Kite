import CoreKit
import Foundation
import os

/// `ProjectFileEnumerating` from ONE `git ls-files` call: tracked files still in the worktree plus untracked files,
/// without ignored ones when `options.respectsGitignore`. Folders are derived from the file paths, so a folder
/// containing no listed file (empty, or only ignored files) is not an entry. Hidden means a path component starting
/// with `.`. A submodule appears as a single file entry (its gitlink).
/// Runs from `root`, so paths come relative to it even when `root` is a subfolder of the repository.
public struct GitLsFilesEnumerator: ProjectFileEnumerating {
    static let subcommand = "ls-files"
    static let baseArguments = ["-z", "-t", "--cached", "--deleted", "--others"]
    static let excludeStandard = "--exclude-standard"
    /// Pathspec magic that turns off glob characters in the folder path.
    static let literalPathspecPrefix = ":(literal)"
    static let endOfOptions = "--"

    private let commands: GitCommandRunner
    private let logger: Logger

    public init(
        runner: any ProcessRunner,
        locator: any ExecutableLocating,
        environment: ShellEnvironment,
        loggerFactory: LoggerFactory
    ) {
        logger = loggerFactory.logger(for: .gitKit)
        commands = GitCommandRunner(runner: runner, locator: locator, environment: environment, logger: logger)
    }

    public func entries(
        under directory: URL,
        root: URL,
        options: FileIndexOptions
    ) async throws(SearchError) -> [IndexedEntry] {
        guard let folder = ProjectPathRules.relativePath(of: directory, root: root) else {
            throw .fileSystem(.outsideProject(directory))
        }
        let result: ProcessResult
        do {
            result = try await commands.run(
                Self.subcommand, arguments: Self.arguments(folder: folder, options: options), in: root,
                timeout: GitKitTiming.lsFilesTimeout
            )
        } catch {
            throw .git(error)
        }
        guard result.succeeded else {
            throw .git(GitFailureClassifier.error(for: result))
        }
        let files: Set<String>
        do {
            files = try GitLsFilesOutputParser.presentFiles([UInt8](result.standardOutput))
        } catch {
            throw .git(error)
        }
        let entries = Self.entries(files: files, below: folder, includeHidden: options.includeHidden)
        logger.debug("ls-files listed \(entries.count) entries")
        return entries
    }

    static func arguments(folder: String, options: FileIndexOptions) -> [String] {
        var arguments = baseArguments
        if options.respectsGitignore {
            arguments.append(excludeStandard)
        }
        arguments.append(endOfOptions)
        if !folder.isEmpty {
            arguments.append(literalPathspecPrefix + folder)
        }
        return arguments
    }

    /// The files plus every folder between `folder` (exclusive) and each file, hidden ones dropped unless asked.
    static func entries(files: Set<String>, below folder: String, includeHidden: Bool) -> [IndexedEntry] {
        let separator = ProjectPathRules.separator
        let prefix = folder.isEmpty ? "" : folder + String(separator)
        var directories: Set<String> = []
        var entries: [IndexedEntry] = []
        for file in files where file.hasPrefix(prefix) {
            if !includeHidden, ProjectPathRules.isHidden(String(file.dropFirst(prefix.count))) {
                continue
            }
            entries.append(IndexedEntry(relativePath: file, isDirectory: false))
            var parent = file[...]
            while let slash = parent.lastIndex(of: separator), slash > parent.startIndex {
                parent = parent[..<slash]
                guard parent.utf8.count > prefix.utf8.count, directories.insert(String(parent)).inserted else { break }
            }
        }
        entries.append(contentsOf: directories.map { IndexedEntry(relativePath: $0, isDirectory: true) })
        return entries
    }
}
