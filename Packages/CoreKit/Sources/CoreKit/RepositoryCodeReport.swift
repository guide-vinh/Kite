import CryptoKit
import Foundation

/// The code a repository chose itself that a user-started git command may run (`RepositoryCodeInspecting`).
public struct RepositoryCodeReport: Sendable, Equatable {
    /// Separates the fields of an item and the items in `fingerprint`'s input; git keys, file names and config values
    /// cannot contain it.
    static let fieldSeparator = "\u{0}"
    static let itemSeparator = "\u{1}"

    /// Stands for the repository in remembered trust: its git common folder (absolute), shared by all its worktrees.
    public var repositoryID: String
    /// Hooks first (by name), then config keys in git's order.
    public var items: [RepositoryCodeItem]

    public init(repositoryID: String, items: [RepositoryCodeItem]) {
        self.repositoryID = repositoryID
        self.items = items
    }

    /// Nothing to ask about.
    public var isEmpty: Bool {
        items.isEmpty
    }

    /// Every item is a hook or the hooks folder, so running the command without hooks runs none of it.
    public var hasOnlyHooks: Bool {
        !items.isEmpty && items.allSatisfy(\.kind.isHook)
    }

    /// SHA-256 (hex) of every item's kind, name, value and content digest: a changed, added or removed item, or a hook
    /// edited in place, changes it.
    public var fingerprint: String {
        let text = items
            .map { item in
                [item.kind.rawValue, item.name, item.value ?? "", item.contentDigest ?? ""]
                    .joined(separator: Self.fieldSeparator)
            }
            .joined(separator: Self.itemSeparator)
        return SHA256.hash(data: Data(text.utf8)).map { String(format: "%02x", $0) }.joined()
    }
}
