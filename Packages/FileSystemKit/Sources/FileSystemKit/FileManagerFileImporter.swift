import CoreKit
import Foundation
import os

/// `FileImporting` backed by `FileManager` (a clone on the same APFS volume). Disk access runs off the caller's actor.
///
/// The copy is made in a temporary folder on the destination's volume and then renamed into place without replacing
/// anything (`ItemRenamer`), so a half-finished copy never shows and Replace trashes the old item only once the new one
/// is ready. Only outcomes are logged; paths are `.private`.
public struct FileManagerFileImporter: FileImporting {
    private let trash: FileManagerFileOperator.Trasher
    private let logger: Logger

    /// - Parameter trash: the Trash call; tests pass a recording fake.
    public init(
        loggerFactory: LoggerFactory,
        trash: @escaping FileManagerFileOperator.Trasher = FileManagerFileOperator.systemTrash
    ) {
        logger = loggerFactory.logger(for: .fileSystemKit)
        self.trash = trash
    }

    @concurrent
    public func copy(
        _ source: URL,
        into folder: URL,
        root: URL,
        policy: FileImportPolicy
    ) async throws(FileSystemError) -> URL {
        do throws(FileSystemError) {
            let copy = try performCopy(
                Self.slashless(source.standardizedFileURL), into: folder, root: root, policy: policy
            )
            logger.info("Copied an item to \(copy.path(percentEncoded: false), privacy: .private)")
            return copy
        } catch {
            logger.error("Copying an item failed: \(String(describing: error), privacy: .private)")
            throw error
        }
    }

    private func performCopy(
        _ source: URL,
        into folder: URL,
        root: URL,
        policy: FileImportPolicy
    ) throws(FileSystemError) -> URL {
        try ProjectContainment.checkFolder(folder, root: root)
        let isFolder = try Self.isFolder(source)
        let target = folder.appending(path: source.lastPathComponent, directoryHint: .notDirectory)
        if isFolder, Self.isAtOrInside(folder, source) {
            throw .copyIntoItself(source)
        }
        try Self.checkTarget(target, of: source, policy: policy)
        let staging = try stagingFolder(for: folder)
        defer { removeStaging(staging) }
        let staged = staging.appending(path: source.lastPathComponent, directoryHint: .notDirectory)
        do {
            try FileManager.default.copyItem(at: source, to: staged)
        } catch {
            throw FileSystemErrorMapping.mapOperation(error, url: source) { .copyFailed($0, code: $1) }
        }
        let copy = switch policy {
        case .refuse: try place(staged, at: target)
        case .replace: try replace(target, with: staged)
        case .keepBoth: try placeBeside(target, staged, isFolder: isFolder)
        case let .duplicate(word): try placeCopy(staged, in: folder, word: word, isFolder: isFolder)
        }
        return folder.appending(
            path: copy.lastPathComponent, directoryHint: isFolder ? .isDirectory : .notDirectory
        )
    }

    private func place(_ staged: URL, at target: URL) throws(FileSystemError) -> URL {
        try ItemRenamer.rename(staged, to: target)
        return target
    }

    /// Moves `staged` to `target`, whose present item goes to the Trash first and comes back if the move fails.
    private func replace(_ target: URL, with staged: URL) throws(FileSystemError) -> URL {
        guard Self.exists(target) else {
            return try place(staged, at: target)
        }
        let trashed: URL?
        do {
            trashed = try trash(target)
        } catch {
            throw FileSystemErrorMapping.mapOperation(error, url: target) { .trashFailed($0, code: $1) }
        }
        do throws(FileSystemError) {
            return try place(staged, at: target)
        } catch {
            restore(trashed, to: target)
            throw error
        }
    }

    private func restore(_ trashed: URL?, to target: URL) {
        guard let trashed else { return }
        do {
            try FileManager.default.moveItem(at: trashed, to: target)
        } catch {
            // The original error is the one shown; the old item is still in the Trash.
            logger.error("A replaced item could not be put back: \(error.localizedDescription, privacy: .private)")
        }
    }

    /// Moves `staged` to the first free name after `target`'s (`target`'s own when it became free).
    private func placeBeside(_ target: URL, _ staged: URL, isFolder: Bool) throws(FileSystemError) -> URL {
        var candidate = target
        for number in KeepBothName.firstNumber ... FileSystemLimits.maxKeepBothNumber {
            do throws(FileSystemError) {
                return try place(staged, at: candidate)
            } catch .nameTaken {
                let name = KeepBothName.candidate(target.lastPathComponent, number: number, isFolder: isFolder)
                candidate = target.deletingLastPathComponent()
                    .appending(path: name, directoryHint: .notDirectory)
            }
        }
        throw .nameTaken(target)
    }

    /// Moves `staged` into `folder` under the first free copy name (`DuplicateName`).
    private func placeCopy(_ staged: URL, in folder: URL, word: String, isFolder: Bool) throws(FileSystemError) -> URL {
        let name = staged.lastPathComponent
        for number in 1 ... FileSystemLimits.maxKeepBothNumber {
            let candidate = DuplicateName.candidate(name, word: word, number: number, isFolder: isFolder)
            do throws(FileSystemError) {
                return try place(staged, at: folder.appending(path: candidate, directoryHint: .notDirectory))
            } catch .nameTaken {
                continue
            }
        }
        throw .nameTaken(folder.appending(path: name, directoryHint: .notDirectory))
    }

    /// Refuses a copy onto itself, a taken name under `.refuse` and a replace of a folder that holds the source.
    /// Duplicate always picks a free name, also for an item in its own folder.
    private static func checkTarget(_ target: URL, of source: URL, policy: FileImportPolicy) throws(FileSystemError) {
        if case .duplicate = policy {
            return
        }
        if ItemRenamer.isSameItem(source, target) {
            throw .alreadyInFolder(source)
        }
        let isTaken = exists(target)
        if isTaken, policy == .refuse {
            throw .nameTaken(target)
        }
        if isTaken, policy == .replace, isAtOrInside(source.deletingLastPathComponent(), target) {
            throw .replacesSource(target)
        }
    }

    // MARK: Staging

    private func stagingFolder(for folder: URL) throws(FileSystemError) -> URL {
        do {
            return try FileManager.default.url(
                for: .itemReplacementDirectory, in: .userDomainMask, appropriateFor: folder, create: true
            )
        } catch {
            throw FileSystemErrorMapping.mapOperation(error, url: folder) { .copyFailed($0, code: $1) }
        }
    }

    private func removeStaging(_ staging: URL) {
        do {
            try FileManager.default.removeItem(at: staging)
        } catch {
            // Only a temporary folder of ours is left behind; the system clears it.
            logger.error("A staging folder could not be removed: \(error.localizedDescription, privacy: .private)")
        }
    }

    // MARK: Checks (the items themselves; a symlink is never followed)

    /// `url` without a trailing slash: with one, the system calls would follow a symlink and miss a file of that name.
    private static func slashless(_ url: URL) -> URL {
        url.deletingLastPathComponent().appending(path: url.lastPathComponent, directoryHint: .notDirectory)
    }

    private static func exists(_ url: URL) -> Bool {
        var attributes = stat()
        return lstat(url.path(percentEncoded: false), &attributes) == 0
    }

    private static func isFolder(_ url: URL) throws(FileSystemError) -> Bool {
        var attributes = stat()
        guard lstat(url.path(percentEncoded: false), &attributes) == 0 else {
            throw FileSystemErrorMapping.mapOperation(errno: errno, url: url)
        }
        return attributes.st_mode & S_IFMT == S_IFDIR
    }

    /// Whether `item` is `container` or inside it, by the identity of every folder above its real place.
    private static func isAtOrInside(_ item: URL, _ container: URL) -> Bool {
        guard let path = PathCoalescer.realPath(of: item) else { return false }
        var current = URL(filePath: path)
        while true {
            if ItemRenamer.isSameItem(current, container) {
                return true
            }
            let parent = current.deletingLastPathComponent()
            guard current.pathComponents.count > 1, parent != current else { return false }
            current = parent
        }
    }
}
