import Foundation

/// The paths one repository judges in an ignore check, and that repository's root.
///
/// `git check-ignore` refuses a path inside a submodule and one behind a symlinked folder, and gives up on the whole
/// batch. So the paths are first split by reading the file system (never git's messages): a path inside a repository
/// nested in the opened one goes to the innermost such repository, and a path behind a symlinked folder goes to none.
struct IgnoreCheckScope: Sendable, Equatable {
    let root: URL
    private(set) var paths: [URL]

    /// At most one scope per repository, in first-seen order. Left out: a path behind a symlinked folder of the
    /// opened repository, and one outside it. Reads the file system once per folder that holds a path.
    static func scopes(for paths: [URL], repositoryRoot: URL) -> [IgnoreCheckScope] {
        let opened = Folder(repositoryRoot)
        var scopes: [IgnoreCheckScope] = []
        var indexes: [URL: Int] = [:]
        var rootsByParent: [URL: URL?] = [:]
        for path in paths {
            let parent = path.standardizedFileURL.deletingLastPathComponent()
            let known = rootsByParent[parent]
            let root = known ?? Self.repositoryRoot(judging: parent, in: opened)
            rootsByParent.updateValue(root, forKey: parent)
            guard let root else { continue }
            if let index = indexes[root] {
                scopes[index].paths.append(path)
            } else {
                indexes[root] = scopes.count
                scopes.append(IgnoreCheckScope(root: root, paths: [path]))
            }
        }
        return scopes
    }

    /// The root of the repository whose rules hold for the items of `url`; `nil` when `opened` has no say there.
    /// Walks up from `url` as it is spelled, so that a link on the way is seen.
    private static func repositoryRoot(judging url: URL, in opened: Folder) -> URL? {
        let folder = Folder(url)
        var current = folder
        var innermost: URL?
        while current.realComponents != opened.realComponents {
            let parent = Folder(current.url.deletingLastPathComponent())
            guard parent.url.pathComponents.count < current.url.pathComponents.count else {
                // The top of the disk: `url` lies outside, or a link outside the repository leads into it.
                return folder.isInside(opened) ? innermost ?? opened.url : nil
            }
            if parent.isInside(opened), current.isSymbolicLink {
                return nil
            }
            if innermost == nil, current.isInside(opened), NestedRepository.isRoot(current.url) {
                innermost = current.url
            }
            current = parent
        }
        return innermost ?? opened.url
    }

    /// A folder as it is spelled, and where it really is.
    private struct Folder {
        let url: URL
        let realComponents: [String]

        init(_ url: URL) {
            self.url = url
            realComponents = url.standardizedFileURL.resolvingSymlinksInPath().pathComponents
        }

        /// The folder itself counts as inside.
        func isInside(_ other: Folder) -> Bool {
            realComponents.starts(with: other.realComponents)
        }

        var isSymbolicLink: Bool {
            // `try?`: a folder that is gone is no link; git then judges its paths by their names.
            (try? url.resourceValues(forKeys: [.isSymbolicLinkKey]))?.isSymbolicLink == true
        }
    }
}
