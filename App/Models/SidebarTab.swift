/// The sidebar's three views, switched by the segmented control (in this order). Each is a tool window
/// (`ToolWindow`); the one shown is persisted (`AppSettings.sidebarToolWindow`), hence `Codable`.
enum SidebarTab: String, Sendable, Equatable, Hashable, CaseIterable, Codable {
    case files
    case changes
    /// Find in Files.
    case search
}
