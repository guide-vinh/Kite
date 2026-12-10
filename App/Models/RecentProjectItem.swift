import Foundation

/// One row of the recent projects list. Missing folders are marked, not removed. The row shows the project's rail
/// avatar: its initials on its avatar fill (the user's colour override when there is one, else the path's colour).
struct RecentProjectItem: Sendable, Equatable, Identifiable {
    let url: URL
    /// `false` when the folder no longer exists (e.g. an unmounted drive).
    let isAvailable: Bool
    /// The avatar fill, as the project rail draws it.
    let avatar: ProjectAvatarColor

    init(url: URL, isAvailable: Bool, avatar: ProjectAvatarColor? = nil) {
        self.url = url
        self.isAvailable = isAvailable
        self.avatar = avatar ?? ProjectAvatarColor(path: url)
    }

    var id: URL {
        url
    }

    var name: String {
        url.lastPathComponent
    }

    /// The avatar's initials, as the project rail draws them.
    var initials: String {
        ProjectInitials.make(from: name)
    }

    var displayPath: String {
        (url.path(percentEncoded: false) as NSString).abbreviatingWithTildeInPath
    }
}
