/// The sidebar's three views, switched by the segmented control (in this order). Each is a tool window
/// (`ToolWindow`); the one shown is persisted (`AppSettings.sidebarToolWindow`), hence `Codable`: the raw values
/// "files" and "changes" stored by earlier versions read unchanged, and Run (step 47, "run") was added after them.
/// Find in Files is a popup, not a segment (step 25 round C2): a stored "search" from an earlier version is
/// unreadable and reads as the key's default, Files.
enum SidebarTab: String, Sendable, Equatable, Hashable, CaseIterable, Codable {
    case files
    case changes
    /// The project's tasks and the problems of the last run (step 47, FR-RUN-05).
    case run
    /// Every agent tab of every open project (G3, form A prototype).
    case sessions
}
