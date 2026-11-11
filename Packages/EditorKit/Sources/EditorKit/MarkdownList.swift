/// A bullet or ordered list; its items hold blocks, so lists nest.
public struct MarkdownList: Sendable, Equatable {
    /// `1.` / `1)` lists; `false` for `-`, `*` and `+` lists.
    public let isOrdered: Bool
    /// The first item's number (ordered lists; 1 for bullet lists).
    public let start: Int
    public let items: [MarkdownListItem]

    public init(isOrdered: Bool, start: Int, items: [MarkdownListItem]) {
        self.isOrdered = isOrdered
        self.start = start
        self.items = items
    }
}
