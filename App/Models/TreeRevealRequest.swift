import Foundation

/// A row the file tree must scroll into view (`FileTreeViewModel.reveal(_:)`, read by `FileTreeView`). Each reveal
/// makes a new request, so revealing the same file again scrolls again.
struct TreeRevealRequest: Sendable, Equatable {
    let url: URL
    let id = UUID()
}
