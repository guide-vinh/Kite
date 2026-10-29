/// What a real file icon is looked up (and cached) by.
///
/// Regular files are keyed by **type** (the lowercased filename extension, `""` for none): their system icon depends
/// only on the type, so a 50k-file tree needs a few dozen icons, the cache hits on almost every row, and no file is
/// read. Items with an icon of their own (packages such as `.app` / `.xcodeproj`, the project folder) are keyed by
/// **path**.
enum FileIconKey: Hashable, Sendable {
    /// A regular file's type: its lowercased filename extension (`""` without one).
    case type(String)
    /// An item whose icon belongs to it (read from disk by path).
    case path(String)
}
