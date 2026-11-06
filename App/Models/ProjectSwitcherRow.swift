import Foundation

/// One row of the project quick switcher (project switcher spec §2): an open project (the current one marked) or a
/// recent project, available or with its folder gone. Pure.
struct ProjectSwitcherRow: Sendable, Equatable, Identifiable {
    enum Kind: Sendable, Equatable {
        /// Open in another window: ↩ switches to it.
        case open
        /// The project of the window showing the card: ↩ only closes the card.
        case current
        /// Not open, last seen on disk: ↩ opens it.
        case recent
        /// Not open and its folder is gone: ↩ does nothing, it stays until the user removes it.
        case missing
    }

    let kind: Kind
    let url: URL
    let name: String
    let initials: String
    let avatar: ProjectAvatarColor
    /// The `~`-abbreviated path.
    let path: String
    /// The rail tile of an open project (branch and status glyphs); `nil` for a recent project.
    let openItem: ProjectRailItem?
    /// The ⌥⌘ slot of an open project, if it has one.
    let shortcutSlot: Int?
    /// Matched characters in `name`, as UTF-16 ranges.
    var nameHighlights: [Range<Int>] = []
    /// Matched characters of the folder part of `path`, as UTF-16 ranges (the name's own are in `nameHighlights`).
    var pathHighlights: [Range<Int>] = []

    var id: URL {
        url
    }

    /// Whether the row lives in the recents list, so it can be removed from it.
    var isRemovable: Bool {
        kind == .recent || kind == .missing
    }

    init(openItem item: ProjectRailItem, isCurrent: Bool, shortcutSlot: Int?) {
        kind = isCurrent ? .current : .open
        url = item.url
        name = item.name
        initials = item.initials
        avatar = item.avatar
        path = RecentProjectItem(url: item.url, isAvailable: true, avatar: item.avatar).displayPath
        openItem = item
        self.shortcutSlot = shortcutSlot
    }

    init(recent item: RecentProjectItem) {
        kind = item.isAvailable ? .recent : .missing
        url = item.url
        name = item.name
        initials = item.initials
        avatar = item.avatar
        path = item.displayPath
        openItem = nil
        shortcutSlot = nil
    }

    /// The recent project this row shows, for the open path.
    var recentItem: RecentProjectItem {
        RecentProjectItem(url: url, isAvailable: kind != .missing, avatar: avatar)
    }
}
