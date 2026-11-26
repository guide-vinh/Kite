import Foundation

/// Refuses to put the copy, its fixtures or anything it opens in a privacy-protected folder (`ProtectedFolders`, LC6):
/// a copy there gets a Files & Folders prompt in front of the person at the Mac and hangs until it is answered.
public struct ProtectedFolderGuard: Sendable {
    public let folders: ProtectedFolders

    public init(folders: ProtectedFolders) {
        self.folders = folders
    }

    /// Throws `ProtectedFolderRefusal` when `url` is in a protected folder; `role` names it in the message.
    public func require(_ url: URL, role: String) throws(ProtectedFolderRefusal) {
        if let folder = folders.folder(containing: url) {
            throw ProtectedFolderRefusal(role: role, path: url.path, folder: folder.path)
        }
    }
}

/// A path the harness refused because it lies in a privacy-protected folder.
public struct ProtectedFolderRefusal: Error, LocalizedError, Equatable {
    public let role: String
    public let path: String
    public let folder: String

    public init(role: String, path: String, folder: String) {
        self.role = role
        self.path = path
        self.folder = folder
    }

    public var errorDescription: String? {
        "safety refusal: the \(role) \(path) is inside the privacy-protected folder \(folder) "
            + "(macOS would ask for access and the copy would hang; LC6)"
    }
}
