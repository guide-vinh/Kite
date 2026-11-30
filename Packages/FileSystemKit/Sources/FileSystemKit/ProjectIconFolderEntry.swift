import Foundation

/// One item of a folder the project icon search lists: its URL and what it is (a symbolic link is never followed as a
/// folder).
struct ProjectIconFolderEntry: Sendable, Equatable {
    let url: URL
    let isFolder: Bool

    var name: String {
        url.lastPathComponent
    }

    /// The items of `folder` that are not symbolic links, sorted by name; none when it cannot be listed.
    static func entries(of folder: URL) -> [ProjectIconFolderEntry] {
        let keys: [URLResourceKey] = [.isDirectoryKey, .isSymbolicLinkKey]
        let urls: [URL]
        do {
            urls = try FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: keys)
        } catch {
            return [] // A folder that cannot be listed holds no icon the search can use; the next place is tried.
        }
        return urls.compactMap { url -> ProjectIconFolderEntry? in
            guard let values = try? url.resourceValues(forKeys: Set(keys)), // Gone meanwhile: not an icon either.
                  values.isSymbolicLink != true
            else {
                return nil
            }
            return ProjectIconFolderEntry(url: url, isFolder: values.isDirectory == true)
        }
        .sorted { $0.name < $1.name }
    }

    /// Whether the search may go into this folder: not hidden, not a bundle, not a dependency or build folder.
    func isSearchable(skipping names: Set<String>) -> Bool {
        isFolder && !name.hasPrefix(".") && !names.contains(name)
            && !ProjectIconLocations.skippedFolderExtensions.contains(url.pathExtension)
    }
}
