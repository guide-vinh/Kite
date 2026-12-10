/// What the menu bar's AI sessions panel does on a click (step 51), handed to its views by
/// `MenuBarStatusItemController`: each one closes the panel, then acts through `MenuBarSessionsViewModel`.
struct MenuBarSessionsActions: Sendable {
    /// A row: Kite comes forward with its project and tab.
    var open: @MainActor @Sendable (MenuBarSessionRow) -> Void
    /// New AI Session in the front project.
    var newSession: @MainActor @Sendable () -> Void
    /// Open Kite.
    var openApp: @MainActor @Sendable () -> Void

    /// Actions that do nothing (renders, previews).
    static let none = MenuBarSessionsActions(open: { _ in }, newSession: {}, openApp: {})
}
