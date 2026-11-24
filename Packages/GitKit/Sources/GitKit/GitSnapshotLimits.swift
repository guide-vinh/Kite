/// The untracked-file limits of one session snapshot (see `GitKitLimits.snapshot*`); tests pass small ones.
struct GitSnapshotLimits: Sendable, Equatable {
    var maxFileBytes: Int64
    var maxUntrackedFiles: Int
    var maxUntrackedBytes: Int64

    static let standard = GitSnapshotLimits(
        maxFileBytes: GitKitLimits.snapshotMaxFileBytes,
        maxUntrackedFiles: GitKitLimits.snapshotMaxUntrackedFiles,
        maxUntrackedBytes: GitKitLimits.snapshotMaxUntrackedBytes
    )
}
