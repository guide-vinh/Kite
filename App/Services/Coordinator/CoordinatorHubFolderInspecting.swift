import Foundation

/// Reads whether a folder may be the coordinator's hub (`CoordinatorHubFolderState`).
protocol CoordinatorHubFolderInspecting: Sendable {
    func state(of folder: URL) async -> CoordinatorHubFolderState
}
