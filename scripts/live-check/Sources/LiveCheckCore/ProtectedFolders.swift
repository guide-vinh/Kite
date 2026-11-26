import Foundation

/// The folders macOS guards with a Files & Folders consent prompt (Documents, Desktop, Downloads). The copy and its
/// fixtures must never live in one (LC6): every new ad-hoc copy asked for access to Documents, and the prompt held the
/// copy's main thread in `FSEventStreamCreate` until someone answered it. Resolved at run time, never hardcoded.
public struct ProtectedFolders: Sendable, Equatable {
    public let folders: [URL]

    public init(folders: [URL]) {
        self.folders = folders.map { $0.standardizedFileURL.resolvingSymlinksInPath() }
    }

    /// The current user's Documents, Desktop and Downloads folders.
    public static func current(fileManager: FileManager = .default) -> ProtectedFolders {
        let kinds: [FileManager.SearchPathDirectory] = [.documentDirectory, .desktopDirectory, .downloadsDirectory]
        return ProtectedFolders(folders: kinds.flatMap { fileManager.urls(for: $0, in: .userDomainMask) })
    }

    /// `true` for a protected folder itself or anything inside one (after resolving `.`, `..` and symbolic links of
    /// the existing part of the path).
    public func contains(_ url: URL) -> Bool {
        let candidate = url.standardizedFileURL.resolvingSymlinksInPath().pathComponents
        return folders.contains { folder in
            let base = folder.pathComponents
            return candidate.count >= base.count && Array(candidate.prefix(base.count)) == base
        }
    }

    /// The first protected folder `url` lies in, for a refusal message.
    public func folder(containing url: URL) -> URL? {
        folders.first { ProtectedFolders(folders: [$0]).contains(url) }
    }
}
