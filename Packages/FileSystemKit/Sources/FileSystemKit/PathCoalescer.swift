import CoreKit
import Foundation

/// Turns a batch of raw FSEvents paths into one `FileChangeEvent` (pure; no I/O after init).
///
/// Every path maps to its parent directory (the root maps to itself), paths outside the root are
/// ignored, `.git` object/log/LFS noise is dropped, and git metadata changes set a flag.
struct PathCoalescer: Sendable, Equatable {
    private static let separator: Character = "/"
    private static let gitDirectory = ".git"
    private static let noiseDirectories: Set<String> = ["objects", "logs", "lfs"]
    private static let metadataFiles: Set<String> = [
        "HEAD", "index", "packed-refs", "MERGE_HEAD", "CHERRY_PICK_HEAD", "REVERT_HEAD",
    ]
    private static let refsDirectory = "refs"
    private static let rebaseDirectories: Set<String> = ["rebase-merge", "rebase-apply"]

    /// The root as the caller gave it; result directories are expressed under this URL.
    let callerRoot: URL
    /// The symlink-resolved, standardized root path (what FSEvents reports and what is watched).
    let resolvedRootPath: String
    /// Root paths to match against (resolved real path first, then the caller's form), no trailing slash.
    let rootPaths: [String]

    /// - Parameters:
    ///   - callerRoot: the root URL the caller passed to the watcher.
    ///   - resolvedRootPath: the symlink-resolved, standardized path of the root (what FSEvents reports).
    init(callerRoot: URL, resolvedRootPath: String) {
        self.callerRoot = callerRoot.standardized
        let callerPath = Self.trimmed(self.callerRoot.path(percentEncoded: false))
        let resolved = Self.trimmed(resolvedRootPath)
        self.resolvedRootPath = resolved
        rootPaths = resolved == callerPath ? [resolved] : [resolved, callerPath]
    }

    /// Resolves `root` through symlinks once with `realpath(3)` (reads the file system).
    /// `URL.resolvingSymlinksInPath()` is not used: it strips `/private`, but FSEvents reports `/private/var/...`.
    init(root: URL) {
        let resolved = Self.realPath(of: root) ?? root.standardized.path(percentEncoded: false)
        self.init(callerRoot: root, resolvedRootPath: resolved)
    }

    /// The canonical path (all symlinks resolved), or `nil` if it cannot be resolved (e.g. missing).
    static func realPath(of url: URL) -> String? {
        url.withUnsafeFileSystemRepresentation { path -> String? in
            guard let path, let resolved = realpath(path, nil) else { return nil }
            defer { free(resolved) }
            return String(cString: resolved)
        }
    }

    /// Returns `nil` when nothing remains after filtering (for example only `.git/objects` noise).
    func coalesce(_ events: [RawFileEvent]) -> FileChangeEvent? {
        var directories = Set<URL>()
        var gitMetadataChanged = false
        var requiresRescan = false
        for event in events {
            if !event.flags.isDisjoint(with: .rescanFlags) {
                requiresRescan = true
            }
            guard let components = relativeComponents(of: event.path) else { continue }
            switch Self.classify(components) {
            case .noise:
                continue
            case .gitMetadata:
                gitMetadataChanged = true
                directories.insert(directoryURL(for: components.dropLast()))
            case .normal:
                directories.insert(directoryURL(for: components.dropLast()))
            }
        }
        guard !directories.isEmpty || gitMetadataChanged || requiresRescan else { return nil }
        return FileChangeEvent(
            directories: directories,
            gitMetadataChanged: gitMetadataChanged,
            requiresRescan: requiresRescan
        )
    }

    private enum PathKind {
        case noise, gitMetadata, normal
    }

    /// Components of `path` relative to the root (empty for the root itself), or `nil` if outside it.
    private func relativeComponents(of path: String) -> [String]? {
        let path = Self.trimmed(path)
        for rootPath in rootPaths {
            if path == rootPath {
                return []
            }
            let prefix = rootPath + String(Self.separator)
            if path.hasPrefix(prefix) {
                return path.dropFirst(prefix.count).split(separator: Self.separator).map(String.init)
            }
        }
        return nil
    }

    /// Applies the `.git` rules to the first `.git` component at any depth.
    private static func classify(_ components: [String]) -> PathKind {
        guard let gitIndex = components.firstIndex(of: gitDirectory) else { return .normal }
        let inside = components[(gitIndex + 1)...]
        guard let first = inside.first else { return .normal }
        if noiseDirectories.contains(first) {
            return .noise
        }
        if inside.count == 1, metadataFiles.contains(first) {
            return .gitMetadata
        }
        if first == refsDirectory, inside.count > 1 {
            return .gitMetadata
        }
        if rebaseDirectories.contains(first) {
            return .gitMetadata
        }
        return .normal
    }

    /// For an event on the root itself (no components) the root is returned.
    private func directoryURL(for parent: ArraySlice<String>) -> URL {
        guard !parent.isEmpty else { return callerRoot }
        let relative = parent.joined(separator: String(Self.separator))
        return callerRoot.appending(path: relative, directoryHint: .isDirectory).standardized
    }

    private static func trimmed(_ path: String) -> String {
        var path = path
        while path.count > 1, path.hasSuffix(String(separator)) {
            path.removeLast()
        }
        return path
    }
}
