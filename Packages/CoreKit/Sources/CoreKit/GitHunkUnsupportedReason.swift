/// Why a hunk action was refused before git ran.
public enum GitHunkUnsupportedReason: Sendable, Equatable {
    /// A binary file has no hunks to apply.
    case binary
    /// A file ↔ symlink (or submodule) change is one object swap, not line hunks.
    case typeChange
    /// A submodule's commit pointer, not file content.
    case submodule
    /// Discarding the only hunk of a file git does not have yet (intent-to-add) would delete the file; the file's own
    /// Discard moves it to the Trash instead.
    case newFile
    /// The action does not fit the diff's side (e.g. unstage on the unstaged side).
    case wrongSide
    /// A line is not valid UTF-8 (or holds U+FFFD), so the shown text cannot be turned back into the file's bytes.
    case undecodableText
}
