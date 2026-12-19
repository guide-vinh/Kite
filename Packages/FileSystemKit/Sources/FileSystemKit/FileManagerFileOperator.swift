import CoreKit
import Foundation
import os

/// `FileOperating` backed by `FileManager` and POSIX calls. Disk access runs off the caller's actor (`@concurrent`).
///
/// Never overwrites (new items use exclusive creation, renames use `RENAME_EXCL`) and never deletes: moving to the
/// Trash goes through the injected `trash` call only. Only outcomes are logged; paths are `.private`.
public struct FileManagerFileOperator: FileOperating {
    /// Moves an item to the Trash and returns where it went (when known).
    public typealias Trasher = @Sendable (URL) throws -> URL?

    private let trash: Trasher
    private let logger: Logger

    /// - Parameter trash: the Trash call; tests pass a recording fake. Defaults to `FileManager.trashItem`.
    public init(loggerFactory: LoggerFactory, trash: @escaping Trasher = FileManagerFileOperator.systemTrash) {
        logger = loggerFactory.logger(for: .fileSystemKit)
        self.trash = trash
    }

    /// The system Trash (`FileManager.trashItem(at:resultingItemURL:)`), recoverable from Finder.
    @Sendable
    public static func systemTrash(_ item: URL) throws -> URL? {
        var resulting: NSURL?
        try FileManager.default.trashItem(at: item, resultingItemURL: &resulting)
        return resulting as URL?
    }

    @concurrent
    public func createFile(named name: String, in directory: URL, root: URL) async throws(FileSystemError) -> URL {
        let url = try destination(named: name, in: directory, root: root, directoryHint: .notDirectory)
        do {
            try Data().write(to: url, options: .withoutOverwriting)
        } catch {
            throw failed("Creating a file", FileSystemErrorMapping.mapOperation(error, url: url, fallback: writeFailed))
        }
        logger.info("Created file \(url.path(percentEncoded: false), privacy: .private)")
        return url
    }

    @concurrent
    public func createFolder(named name: String, in directory: URL, root: URL) async throws(FileSystemError) -> URL {
        let url = try destination(named: name, in: directory, root: root, directoryHint: .isDirectory)
        do {
            try FileManager.default.createDirectory(at: url, withIntermediateDirectories: false)
        } catch {
            throw failed(
                "Creating a folder", FileSystemErrorMapping.mapOperation(error, url: url, fallback: writeFailed)
            )
        }
        logger.info("Created folder \(url.path(percentEncoded: false), privacy: .private)")
        return url
    }

    @concurrent
    public func rename(_ item: URL, to newName: String, root: URL) async throws(FileSystemError) -> URL {
        do throws(FileSystemError) {
            try FileNameValidator.validate(newName)
            try ProjectContainment.checkItem(item, root: root)
            let source = item.standardizedFileURL
            guard newName != source.lastPathComponent else {
                return item // Same name: nothing to do.
            }
            let target = source.deletingLastPathComponent()
                .appending(path: newName, directoryHint: item.hasDirectoryPath ? .isDirectory : .notDirectory)
            try ItemRenamer.rename(source, to: target)
            logger.info("Renamed item to \(target.path(percentEncoded: false), privacy: .private)")
            return target
        } catch {
            throw failed("Renaming", error)
        }
    }

    @concurrent
    @discardableResult
    public func moveToTrash(_ item: URL, root: URL) async throws(FileSystemError) -> URL? {
        do throws(FileSystemError) {
            try ProjectContainment.checkItem(item, root: root)
        } catch {
            throw failed("Moving to the Trash", error)
        }
        do {
            let trashed = try trash(item)
            logger.info("Moved item to the Trash: \(item.path(percentEncoded: false), privacy: .private)")
            return trashed
        } catch {
            throw failed(
                "Moving to the Trash", FileSystemErrorMapping.mapOperation(error, url: item, fallback: trashFailed)
            )
        }
    }

    @concurrent
    @discardableResult
    public func moveItem(_ item: URL, to destination: URL, root: URL) async throws(FileSystemError) -> URL {
        do throws(FileSystemError) {
            guard item.standardizedFileURL.path(percentEncoded: false) != root.standardizedFileURL
                .path(percentEncoded: false)
            else {
                throw .projectRootNotModifiable(item)
            }
            try ProjectContainment.checkFolder(destination.deletingLastPathComponent(), root: root)
            try ItemRenamer.rename(item.standardizedFileURL, to: destination.standardizedFileURL)
            logger.info("Moved item to \(destination.path(percentEncoded: false), privacy: .private)")
            return destination
        } catch {
            throw failed("Moving an item", error)
        }
    }

    // MARK: Private

    /// Validates `name` and the folder, then returns the new item's URL inside `directory`.
    private func destination(
        named name: String,
        in directory: URL,
        root: URL,
        directoryHint: URL.DirectoryHint
    ) throws(FileSystemError) -> URL {
        do throws(FileSystemError) {
            try FileNameValidator.validate(name)
            try ProjectContainment.checkFolder(directory, root: root)
            return directory.appending(path: name, directoryHint: directoryHint)
        } catch {
            throw failed("Creating an item", error)
        }
    }

    private func failed(_ operation: String, _ error: FileSystemError) -> FileSystemError {
        logger.error("\(operation, privacy: .public) failed: \(String(describing: error), privacy: .private)")
        return error
    }

    private func writeFailed(_ url: URL, _ code: Int) -> FileSystemError {
        .writeFailed(url, code: code)
    }

    private func trashFailed(_ url: URL, _ code: Int) -> FileSystemError {
        .trashFailed(url, code: code)
    }
}
