import Foundation

/// The copy's per-user state the cleanup removes, all derived from `CopyIdentity`: the preferences file, the saved
/// application state, and every `Application Support`, `Caches` and `HTTPStorages` entry whose name starts with the
/// copy's bundle id. Directory listings come from the caller, so this stays pure.
public struct CleanupPlan: Sendable {
    /// Library folders whose entries named after the copy's bundle id are removed.
    public static let prefixFolders = ["Application Support", "Caches", "HTTPStorages"]

    public let identity: CopyIdentity
    public let library: URL

    public init(identity: CopyIdentity, home: URL) {
        self.identity = identity
        library = home.appendingPathComponent("Library", isDirectory: true)
    }

    public var preferencesFile: URL {
        library.appendingPathComponent("Preferences", isDirectory: true)
            .appendingPathComponent(identity.bundleID + ".plist", isDirectory: false)
    }

    public var savedState: URL {
        library.appendingPathComponent("Saved Application State", isDirectory: true)
            .appendingPathComponent(identity.bundleID + ".savedState", isDirectory: true)
    }

    public var prefixFolderURLs: [URL] {
        Self.prefixFolders.map { library.appendingPathComponent($0, isDirectory: true) }
    }

    /// Entries of one prefix folder that belong to the copy (`<bundle id>` or `<bundle id>.<anything>`).
    public func copyEntries(in folder: URL, names: [String]) -> [URL] {
        names.filter { $0 == identity.bundleID || $0.hasPrefix(identity.bundleID + ".") }
            .sorted()
            .map { folder.appendingPathComponent($0) }
    }

    /// Every target, each checked by `CleanupPathPolicy`; throws on the first refused path (nothing is deleted then).
    public func targets(listings: [URL: [String]]) throws -> [URL] {
        var urls = [preferencesFile, savedState]
        for folder in prefixFolderURLs {
            urls += copyEntries(in: folder, names: listings[folder] ?? [])
        }
        let policy = CleanupPathPolicy(identity: identity)
        for url in urls {
            try policy.validate(url.path)
        }
        return urls
    }
}
