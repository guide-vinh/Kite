/// A table column's alignment from its delimiter cell: `---` / `:---` leading, `---:` trailing, `:---:` center.
public enum MarkdownTableAlignment: Sendable, Equatable {
    case leading
    case center
    case trailing
}
