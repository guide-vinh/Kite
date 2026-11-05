/// The sidebar's two views, switched by the segmented control (in this order). Each is a tool window
/// (`ToolWindow`); the one shown is persisted (`AppSettings.sidebarToolWindow`), hence `Codable`. Find in Files is a
/// popup, not a segment (step 25 round C2): a stored "search" from an earlier version is unreadable and reads as the
/// key's default, Files.
enum SidebarTab: String, Sendable, Equatable, Hashable, CaseIterable, Codable {
    case files
    case changes
}
