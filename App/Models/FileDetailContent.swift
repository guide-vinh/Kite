/// What the main area shows for the tree selection.
enum FileDetailContent: Sendable, Equatable {
    /// Nothing selected: the project summary.
    case none
    /// A selected file or folder.
    case item(FileDetail)
}
