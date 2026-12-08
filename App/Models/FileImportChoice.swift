/// The answer to "an item of that name is already there" (`FileImportPrompter`).
enum FileImportChoice: Sendable, Equatable {
    case replace
    case keepBoth
    /// Stops the whole drop; what was copied before stays.
    case cancel
}
