/// Why an item on disk has no row in the file tree.
enum TreeHidingRule: Sendable, Hashable {
    /// "Show Hidden Files" is off and the item is a hidden file.
    case hiddenFiles
    /// "Respect .gitignore" is on and the repository ignores the item.
    case gitignore
}
