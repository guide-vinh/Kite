import Foundation

/// Shows local files in the system's Quick Look panel (G11: an image path printed in the terminal; TREEQL: the Files
/// tree). The panel is the system's own; nothing is fetched and no file is launched.
public protocol QuickLookPresenting: Sendable {
    /// Shows `files` in the panel, starting at `index` (the panel's arrows step through the others).
    @MainActor
    func preview(_ files: [URL], at index: Int)

    /// Shows `files` for `follower` (TREEQL): the keys the panel itself does not use while it is the key window (↑, ↓,
    /// Space) go to `follower.onKey`, so the source can move its selection or close the panel, as in Finder.
    @MainActor
    func preview(_ files: [URL], at index: Int, follower: QuickLookFollower)

    /// Whether the panel is open and still shows what `followerID`'s last `preview` gave it.
    @MainActor
    func isShowing(for followerID: UUID) -> Bool

    /// Closes the panel when it shows `followerID`'s files; does nothing when it shows another source's.
    @MainActor
    func close(for followerID: UUID)
}
