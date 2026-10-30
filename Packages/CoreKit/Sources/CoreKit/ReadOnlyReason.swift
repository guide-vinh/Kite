/// Why a loaded text file cannot be edited.
public enum ReadOnlyReason: Sendable, Equatable, Hashable, CaseIterable {
    /// The file is larger than `TextFileLimits.maxEditableSize`.
    case tooLargeToEdit
    /// The current user may not write the file.
    case notWritable
}
