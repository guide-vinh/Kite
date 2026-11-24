/// Where ⌘T and the "+" button start a new terminal tab's shell (Settings → Terminal → New tabs open in). Open
/// Terminal Here and New AI Session keep their own folders whatever this says.
enum TerminalNewTabFolder: String, Codable, Sendable, CaseIterable {
    /// The project root.
    case projectFolder
    /// The selected tab's current folder (its shell's, read with libproc); the project root when there is no
    /// selected tab, its shell has ended, or its folder is unknown or gone.
    case currentTabFolder
}
