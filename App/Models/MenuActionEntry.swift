/// One action of Search Everywhere's Actions tab: a main-menu item as a value, read when the card opens
/// (`MainMenuActionProvider`). It holds no `NSMenuItem`: SwiftUI replaces its items when it updates a menu, so running
/// the action finds the item again by `path` at that moment.
struct MenuActionEntry: Identifiable, Hashable, Sendable {
    /// The titles from the top-level menu down to the item, e.g. ["Edit", "Find…"] or ["View", "Tool Windows",
    /// "Files"].
    let path: [String]
    /// The item's key equivalent as menus show it (e.g. "⇧⌘F"); `nil` without one.
    let shortcutText: String?
    /// Whether the item could run when the card opened (a disabled one is listed dimmed and does not run).
    let isEnabled: Bool

    var id: [String] {
        path
    }

    /// The item's title.
    var title: String {
        path.last ?? ""
    }

    /// The title of the menu that holds the item (shown next to the title), e.g. "Edit" or "Tool Windows".
    var menuTitle: String {
        path.dropLast().last ?? ""
    }
}
