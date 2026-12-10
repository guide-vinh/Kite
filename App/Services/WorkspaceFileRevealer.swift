import AppKit

/// `FileRevealing` backed by `NSWorkspace`: opens Finder with the item selected.
struct WorkspaceFileRevealer: FileRevealing {
    @MainActor
    func reveal(_ url: URL) {
        NSWorkspace.shared.activateFileViewerSelecting([url])
    }
}
