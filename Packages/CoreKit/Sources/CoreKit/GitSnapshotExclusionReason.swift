/// Why an untracked path is not in a session snapshot (`GitSnapshotExclusion`).
public enum GitSnapshotExclusionReason: Sendable, Equatable, Hashable {
    /// A file over the per-file snapshot limit; its `lstat` size.
    case tooLarge(bytes: Int64)
    /// An untracked folder with its own repository (git lists it as `name/`, never its files).
    case nestedRepository
    /// A FIFO, socket or device: git records no content for it.
    case notARegularFile
    /// Gone between the listing and the size check.
    case vanished
    /// Listed, but its `lstat` failed for another reason than its absence (permissions, an I/O error).
    case unreadable
}
