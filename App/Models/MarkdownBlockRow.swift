import EditorKit

/// A top-level block of the Markdown preview with a stable identity for the lazy list: a heading is identified by its
/// anchor (so `#anchor` links scroll to it, `MarkdownBlockRow.id(anchor:)`), any other block by its position.
struct MarkdownBlockRow: Identifiable, Equatable {
    let id: String
    let block: MarkdownBlock

    static func rows(_ blocks: [MarkdownBlock]) -> [Self] {
        blocks.enumerated().map { offset, block in
            if case let .heading(_, _, anchor) = block {
                return Self(id: id(anchor: anchor), block: block)
            }
            return Self(id: "block-\(offset)", block: block)
        }
    }

    /// The row identity of the heading with `anchor`.
    static func id(anchor: String) -> String {
        "heading-\(anchor)"
    }
}
