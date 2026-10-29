import Foundation

/// One row of the recent projects list. Missing folders are marked, not removed.
struct RecentProjectItem: Sendable, Equatable, Identifiable {
    let url: URL
    /// `false` when the folder no longer exists (e.g. an unmounted drive).
    let isAvailable: Bool

    var id: URL {
        url
    }

    var name: String {
        url.lastPathComponent
    }

    var displayPath: String {
        (url.path(percentEncoded: false) as NSString).abbreviatingWithTildeInPath
    }
}
