import Foundation

/// How many more folders the search may list (`FileSystemLimits.projectIconMaxFoldersListed`).
struct ProjectIconListingBudget {
    var remaining: Int

    /// The folder's entries, or `nil` once the budget is spent.
    mutating func list(_ folder: URL) -> [ProjectIconFolderEntry]? {
        guard remaining > 0 else {
            return nil
        }
        remaining -= 1
        return ProjectIconFolderEntry.entries(of: folder)
    }
}
