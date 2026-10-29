import Foundation

/// Asks the user to choose a folder.
@MainActor
protocol FolderPicking {
    /// Returns the chosen folder, or `nil` when the user cancelled.
    func pickFolder() async -> URL?
}
