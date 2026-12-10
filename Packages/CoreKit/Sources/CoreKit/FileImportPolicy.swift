/// What a copy does when the destination folder already has an item of that name (`FileImporting`).
public enum FileImportPolicy: Sendable, Equatable {
    /// Copies nothing and throws `FileSystemError.nameTaken`.
    case refuse
    /// Moves the existing item to the Trash, then takes its name.
    case replace
    /// Keeps the existing item: the copy gets the next free name ("notes 2.txt").
    case keepBoth
    /// Finder's Duplicate: always a new item beside the others, named with `word` ("notes copy.txt", then
    /// "notes copy 2.txt"), also when the source is in that folder. `word` is localized by the caller.
    case duplicate(word: String)
}
