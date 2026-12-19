import Foundation

/// A Move to Trash of one or several tree items waiting for the user's confirmation (ONE dialog for all, TREEMULTI-A).
/// Nothing is trashed until it is confirmed. An item inside another item of the request is dropped: trashing the
/// folder takes it along, and a second trash of it would fail.
struct TrashRequest: Equatable, Identifiable, Sendable {
    let id = UUID()
    /// The items, in the tree's order, none inside another.
    let items: [URL]

    init(items: [URL]) {
        let keys = items.map(DirectoryKey.init)
        self.items = zip(items, keys).filter { _, key in
            !keys.contains { key.isDescendant(of: $0) }
        }.map(\.0)
    }

    init(item: URL) {
        self.init(items: [item])
    }

    /// The single item of a one-item request; `nil` for several.
    var item: URL? {
        items.count == 1 ? items.first : nil
    }

    /// The name shown in the confirmation dialog for one item.
    var displayName: String {
        item?.lastPathComponent ?? ""
    }
}
