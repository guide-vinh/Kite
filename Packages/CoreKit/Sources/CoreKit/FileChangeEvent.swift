import Foundation

/// A debounced batch of file system changes under a watched root.
public struct FileChangeEvent: Sendable, Equatable {
    /// Affected directories, expressed under the caller's `root` URL. Refresh only these subtrees.
    public let directories: Set<URL>
    /// Git metadata that affects status/branch changed (`.git/HEAD`, `.git/index`, refs, ...).
    public let gitMetadataChanged: Bool
    /// Events were dropped, a subtree must be rescanned, or the root itself changed: refresh everything.
    public let requiresRescan: Bool

    public init(directories: Set<URL>, gitMetadataChanged: Bool, requiresRescan: Bool) {
        self.directories = directories
        self.gitMetadataChanged = gitMetadataChanged
        self.requiresRescan = requiresRescan
    }

    /// One event that stands for this one and `later`.
    public func merged(with later: FileChangeEvent) -> FileChangeEvent {
        FileChangeEvent(
            directories: directories.union(later.directories),
            gitMetadataChanged: gitMetadataChanged || later.gitMetadataChanged,
            requiresRescan: requiresRescan || later.requiresRescan
        )
    }
}
