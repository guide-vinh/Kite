import Foundation

/// The open project a file belongs to (FR-PRJ-11): of the project folders that contain it, the deepest (nested
/// roots: the inner project wins). Pure: both sides must already be canonical (`OpenedFile`, the validated project
/// URLs), so a path through a symbolic link compares equal to its target.
enum ProjectRootMatch {
    static func deepest(containing file: URL, among roots: [URL]) -> URL? {
        let item = DirectoryKey(file)
        return roots
            .filter { item.isDescendant(of: DirectoryKey($0)) }
            .max { DirectoryKey($0).path.count < DirectoryKey($1).path.count }
    }
}
