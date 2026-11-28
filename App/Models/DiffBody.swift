import EditorKit

/// What a diff tab shows under its header.
enum DiffBody: Sendable, Equatable {
    case loading
    case lines(DiffDocument)
    case binary(old: Int64?, new: Int64?)
    /// `exceedsFileLimit`: the file is over `Limits.maxEditableFileSize`; otherwise only the diff is too large.
    case large(exceedsFileLimit: Bool)
    case renamedOnly
    case modeChanged(DiffModeChange)
    /// The file is unchanged, or nothing remains on either side.
    case noChanges
    /// A file with no content was added or deleted.
    case emptyFile
    /// A conflicted file with no markers left.
    case noConflictMarkers
    /// The load failed; the tab words the error in its `\.locale`'s language.
    case failed(DiffLoadFailure)
}
