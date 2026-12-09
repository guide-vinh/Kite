import CoreKit
import Foundation
import os

/// Lists one directory level with `FileManager`, off the caller's actor.
///
/// Symlinks are never followed for listing; their target type is resolved once for `isDirectory`, and a link to a
/// folder is marked when that folder holds the link (`FileNode.isLinkToItsOwnFolder`, no loop in the tree).
public struct FileManagerDirectoryLister: DirectoryListing {
    /// Prefetched in the single `contentsOfDirectory` call (one pass for 50k entries).
    private static let resourceKeys: [URLResourceKey] = [
        .isDirectoryKey, .isSymbolicLinkKey, .isHiddenKey, .isPackageKey,
    ]
    private static let dotPrefix = "."
    /// Finder-like name comparison, equivalent to `localizedStandardCompare` but with an explicit locale.
    private static let compareOptions: String.CompareOptions = [.caseInsensitive, .numeric, .widthInsensitive]

    private let logger: Logger
    private let locale: Locale

    /// - Parameter locale: collation locale for name ordering; injected so ordering does not depend on
    ///   ambient machine state in tests.
    public init(loggerFactory: LoggerFactory, locale: Locale = .autoupdatingCurrent) {
        logger = loggerFactory.logger(for: .fileSystemKit)
        self.locale = locale
    }

    @concurrent
    public func children(of directory: URL, options: ListingOptions) async throws(FileSystemError) -> [FileNode] {
        do throws(FileSystemError) {
            try DirectoryValidator.validate(directory)
            let urls = try contents(of: directory)
            let nodes = urls.compactMap { node(for: $0, in: directory) }
            let visible = options.includeHidden ? nodes : nodes.filter { !$0.isHidden }
            let locale = locale
            return visible.sorted { Self.precedes($0, $1, locale: locale) }
        } catch {
            let path = directory.path(percentEncoded: false)
            logger
                .error("Listing failed for \(path, privacy: .private): \(String(describing: error), privacy: .private)")
            throw error
        }
    }

    /// Finder order: directories first, then a Finder-like compare in `locale`; ties broken by `<` for determinism.
    static func precedes(_ lhs: FileNode, _ rhs: FileNode, locale: Locale) -> Bool {
        if lhs.isDirectory != rhs.isDirectory {
            return lhs.isDirectory
        }
        switch lhs.name.compare(rhs.name, options: compareOptions, range: nil, locale: locale) {
        case .orderedAscending: return true
        case .orderedDescending: return false
        case .orderedSame: return lhs.name < rhs.name
        }
    }

    /// Lists the folder `directory` resolves to: a link to a folder (a tree node's URL, without a directory hint) is
    /// otherwise refused with ENOTDIR. `node(for:in:)` builds each child's URL under `directory` itself.
    private func contents(of directory: URL) throws(FileSystemError) -> [URL] {
        do {
            return try FileManager.default.contentsOfDirectory(
                at: directory.resolvingSymlinksInPath(),
                includingPropertiesForKeys: Self.resourceKeys,
                options: []
            )
        } catch {
            throw FileSystemErrorMapping.map(error, url: directory)
        }
    }

    private func node(for entry: URL, in directory: URL) -> FileNode? {
        let values: URLResourceValues
        do {
            values = try entry.resourceValues(forKeys: Set(Self.resourceKeys))
        } catch {
            // The entry vanished between listing and reading its attributes; skip it, the watcher
            // reports the change and the directory is listed again.
            let path = entry.path(percentEncoded: false)
            logger.error("Skipping entry \(path, privacy: .private): \(error.localizedDescription, privacy: .private)")
            return nil
        }
        let name = entry.lastPathComponent
        let isSymlink = values.isSymbolicLink == true
        let isDirectory = isSymlink ? Self.symlinkTargetIsDirectory(entry) : values.isDirectory == true
        let hint: URL.DirectoryHint = isDirectory && !isSymlink ? .isDirectory : .notDirectory
        return FileNode(
            url: directory.appending(path: name, directoryHint: hint),
            name: name,
            isDirectory: isDirectory,
            isHidden: name.hasPrefix(Self.dotPrefix) || values.isHidden == true,
            isSymlink: isSymlink,
            isPackage: values.isPackage == true,
            isLinkToItsOwnFolder: isSymlink && isDirectory && Self.linkHoldsItself(entry, in: directory)
        )
    }

    /// Whether the folder the link `link` points to is `directory` or a folder above it, both with every link resolved.
    static func linkHoldsItself(_ link: URL, in directory: URL) -> Bool {
        let target = link.resolvingSymlinksInPath().standardizedFileURL.pathComponents
        let folder = directory.resolvingSymlinksInPath().standardizedFileURL.pathComponents
        return folder.starts(with: target)
    }

    /// Resolves the link once (no recursion into the target). A broken or looping link is not a directory.
    private static func symlinkTargetIsDirectory(_ link: URL) -> Bool {
        do {
            return try link.resolvingSymlinksInPath().resourceValues(forKeys: [.isDirectoryKey]).isDirectory == true
        } catch {
            return false
        }
    }
}
