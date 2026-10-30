import CoreKit
import Foundation
import os

/// `ProjectFileEnumerating` from ONE `git ls-files` call: tracked files still in the worktree plus untracked files,
/// without ignored ones when `options.respectsGitignore`. Folders are derived from the file paths, so a folder
/// containing no listed file (empty, or only ignored files) is not an entry. Hidden means a path component starting
/// with `.`. A submodule appears as a single file entry (its gitlink); an untracked nested repository as a single
/// folder entry (git lists it as `nested/` and does not look inside).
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
        let listing: GitLsFilesListing
        do {
            listing = try GitLsFilesOutputParser.presentEntries([UInt8](result.standardOutput))
        } catch {
            throw .git(error)
        }
        let entries = Self.entries(
            files: listing.files, directories: listing.directories, below: folder, includeHidden: options.includeHidden
        )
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

    /// The files plus every folder between `folder` (exclusive) and each file, plus the listed `directories` and the
    /// folders above them; hidden ones dropped unless asked. Each folder appears once.
    static func entries(
        files: Set<String>,
        directories listed: Set<String> = [],
        below folder: String,
        includeHidden: Bool
    ) -> [IndexedEntry] {
        let prefix = folder.isEmpty ? "" : folder + String(ProjectPathRules.separator)
        let isVisible = { (path: String) -> Bool in
            guard path.hasPrefix(prefix) else { return false }
            return includeHidden || !ProjectPathRules.isHidden(String(path.dropFirst(prefix.count)))
        }
        var directories: Set<String> = []
        var entries: [IndexedEntry] = []
        for file in files where isVisible(file) {
            entries.append(IndexedEntry(relativePath: file, isDirectory: false))
            insertFolders(of: file, below: prefix, into: &directories)
        }
        for directory in listed where directory.utf8.count > prefix.utf8.count && isVisible(directory) {
            directories.insert(directory)
            insertFolders(of: directory, below: prefix, into: &directories)
        }
        entries.append(contentsOf: directories.map { IndexedEntry(relativePath: $0, isDirectory: true) })
        return entries
    }

    /// Adds every folder above `path` that lies below `prefix`, stopping at the first one already known.
    private static func insertFolders(of path: String, below prefix: String, into directories: inout Set<String>) {
        var parent = path[...]
        while let slash = parent.lastIndex(of: ProjectPathRules.separator), slash > parent.startIndex {
            parent = parent[..<slash]
            guard parent.utf8.count > prefix.utf8.count, directories.insert(String(parent)).inserted else { break }
        }
    }
}
