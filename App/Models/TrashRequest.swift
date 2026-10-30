import Foundation

/// A Move to Trash waiting for the user's confirmation. Nothing is trashed until it is confirmed.
struct TrashRequest: Equatable, Identifiable, Sendable {
    let id = UUID()
    let item: URL

    /// The name shown in the confirmation dialog.
    var displayName: String {
        item.lastPathComponent
    }
}
