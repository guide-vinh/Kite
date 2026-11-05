import Foundation

extension ProjectPickerViewModel {
    /// A folder dropped on the Welcome window: opened through the same path as Open Folder… (`open(_:reportingTo:)`:
    /// validated, recorded in the recents, errors in the Welcome banner). Returns `false` when nothing in the drop is a
    /// file URL (the drop is refused); otherwise `true`, with the project, or `nil` after a reported error.
    func openDropped(_ urls: [URL]) async -> (accepted: Bool, project: Project?) {
        guard let url = FolderDrop.candidate(from: urls) else {
            return (false, nil)
        }
        return await (true, open(url, reportingTo: nil))
    }
}
