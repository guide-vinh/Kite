/// What a copy does when the destination folder already has an item of that name (`FileImporting`).
public enum FileImportPolicy: Sendable, Equatable {
    /// Copies nothing and throws `FileSystemError.nameTaken`.
    case refuse
    /// Moves the existing item to the Trash, then takes its name.
    case replace
    /// Keeps the existing item: the copy gets the next free name ("notes 2.txt").
    case keepBoth
}
