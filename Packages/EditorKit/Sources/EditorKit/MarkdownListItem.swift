/// One list item: its blocks (a paragraph, then maybe nested lists, code, quotes) and, for a task item (`- [ ]`,
/// `- [x]`), whether it is checked.
public struct MarkdownListItem: Sendable, Equatable {
    /// `nil` for a plain item; `true` / `false` for a checked / open task.
    public let isChecked: Bool?
    public let blocks: [MarkdownBlock]

    public init(isChecked: Bool? = nil, blocks: [MarkdownBlock]) {
        self.isChecked = isChecked
        self.blocks = blocks
    }
}
