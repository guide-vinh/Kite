import Foundation

/// A source the Quick Look panel follows (TREEQL: the Files tree): its identity, and where the panel sends the keys it
/// does not use itself while it is the key window.
public struct QuickLookFollower: Sendable {
    public let id: UUID
    public let onKey: @MainActor @Sendable (QuickLookKey) -> Void

    public init(id: UUID, onKey: @escaping @MainActor @Sendable (QuickLookKey) -> Void) {
        self.id = id
        self.onKey = onKey
    }
}
