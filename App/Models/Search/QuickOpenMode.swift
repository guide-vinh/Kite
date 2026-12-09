/// What the Quick Open card lists: the project's files (Go to File) or the window's open tabs in recent order
/// (Recent Files).
enum QuickOpenMode: Sendable, Equatable {
    case files
    case recentFiles
}
