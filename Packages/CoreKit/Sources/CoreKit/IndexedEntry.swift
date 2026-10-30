/// One file or folder in a project's file index.
public struct IndexedEntry: Sendable, Equatable, Hashable {
    /// Path relative to the project root, components separated by `/`, no leading or trailing `/`.
    public let relativePath: String
    public let isDirectory: Bool

    public init(relativePath: String, isDirectory: Bool) {
        self.relativePath = relativePath
        self.isDirectory = isDirectory
    }
}
