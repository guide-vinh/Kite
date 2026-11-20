import CoreKit
import Foundation
import os

/// `ProjectTaskDetecting` that reads the root Makefile, the root `package.json` and the `Package.swift` files of a
/// project (FR-RUN-01, FR-RUN-02). File I/O runs off the caller's actor (`@concurrent`); each manifest read is capped
/// at `maxManifestBytes`. An unlistable root folder is one failure (its path is the folder's name, `sourcePath` is
/// `""`). Never runs a process. Logs counts only, never task names or file contents.
public struct ProjectTaskDetector: ProjectTaskDetecting {
    private let logger: Logger
    private let maxManifestBytes: Int
    private let packageLocator: SwiftPackageLocator

    public init(
        loggerFactory: LoggerFactory,
        maxManifestBytes: Int = FileSystemLimits.projectTaskManifestMaxBytes,
        packageLocator: SwiftPackageLocator = SwiftPackageLocator()
    ) {
        logger = loggerFactory.logger(for: .fileSystemKit)
        self.maxManifestBytes = maxManifestBytes
        self.packageLocator = packageLocator
    }

    @concurrent
    public func detectTasks(in projectRoot: URL) async -> ProjectTaskDetection {
        var tasks: [ProjectTask] = []
        var failures: [ProjectTaskSourceFailure] = []
        let rootNames: Set<String>
        do {
            rootNames = try Self.fileNames(in: projectRoot)
        } catch {
            let error = ProjectTaskError.unreadable(path: projectRoot.lastPathComponent)
            failures.append(ProjectTaskSourceFailure(sourcePath: "", error: error))
            rootNames = []
        }
        var skipped = 0
        func collect(_ result: Result<(tasks: [ProjectTask], skippedNames: Int), ProjectTaskError>?) {
            switch result {
            case let .success(found):
                tasks += found.tasks
                skipped += found.skippedNames
            case let .failure(error):
                failures.append(ProjectTaskSourceFailure(sourcePath: error.path, error: error))
            case nil:
                break
            }
        }
        collect(makefileTasks(in: projectRoot, rootNames: rootNames))
        collect(packageScriptTasks(in: projectRoot, rootNames: rootNames))
        let packages = packageLocator.tasks(in: projectRoot)
        tasks += packages.tasks
        skipped += packages.skippedNames
        log(taskCount: tasks.count, failureCount: failures.count, skipped: skipped, unlisted: packages.unlistedFolders)
        return ProjectTaskDetection(tasks: tasks, failures: failures)
    }

    private func makefileTasks(
        in root: URL, rootNames: Set<String>
    ) -> Result<(tasks: [ProjectTask], skippedNames: Int), ProjectTaskError>? {
        guard let name = MakefileTargetParser.fileNames.first(where: rootNames.contains) else { return nil }
        return Result { () throws(ProjectTaskError) in
            let data = try readManifest(root.appending(path: name, directoryHint: .notDirectory), sourcePath: name)
            // Invalid UTF-8 becomes U+FFFD; a target holding it is skipped as untypeable, the others still come.
            return MakefileTargetParser.tasks(in: String(decoding: data, as: UTF8.self))
        }
    }

    private func packageScriptTasks(
        in root: URL, rootNames: Set<String>
    ) -> Result<(tasks: [ProjectTask], skippedNames: Int), ProjectTaskError>? {
        let name = PackageScriptsParser.fileName
        guard rootNames.contains(name) else { return nil }
        let manager = PackageScriptsParser.manager(forFileNames: rootNames)
        return Result { () throws(ProjectTaskError) in
            let data = try readManifest(root.appending(path: name, directoryHint: .notDirectory), sourcePath: name)
            return try PackageScriptsParser.tasks(in: data, manager: manager, sourcePath: name)
        }
    }

    /// Reads at most `maxManifestBytes` of `url`; one byte more means the file is too large.
    private func readManifest(_ url: URL, sourcePath: String) throws(ProjectTaskError) -> Data {
        let data: Data
        do {
            let handle = try FileHandle(forReadingFrom: url)
            defer {
                // Closing a read-only handle cannot lose data; a failure here changes nothing for the caller.
                try? handle.close()
            }
            data = try handle.read(upToCount: maxManifestBytes + 1) ?? Data()
        } catch {
            throw .unreadable(path: sourcePath)
        }
        guard data.count <= maxManifestBytes else { throw .tooLarge(path: sourcePath) }
        return data
    }

    /// The names in the root folder (actual case, so make's file order is honoured on any file system).
    private static func fileNames(in root: URL) throws -> Set<String> {
        try Set(FileManager.default.contentsOfDirectory(atPath: root.path(percentEncoded: false)))
    }

    private func log(taskCount: Int, failureCount: Int, skipped: Int, unlisted: Int) {
        logger.info("""
        Detected \(taskCount, privacy: .public) project tasks, \(failureCount, privacy: .public) failed sources, \
        \(skipped, privacy: .public) untypeable names skipped, \(unlisted, privacy: .public) folders not listed
        """)
    }
}
