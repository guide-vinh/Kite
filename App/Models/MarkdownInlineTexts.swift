import EditorKit
import Foundation

/// The parsed inline text (`MarkdownInlineText.parsed(_:)`) of every heading, paragraph and table cell of a Markdown
/// document, keyed by its source. Built off the main actor together with the blocks, so the preview's views only
/// style it.
struct MarkdownInlineTexts: Equatable, Sendable {
    private var texts: [String: AttributedString] = [:]

    init(_ blocks: [MarkdownBlock]) {
        add(blocks)
    }

    /// The parsed inline text of `source`; its plain text when `source` is not one of the document's inline texts.
    func text(_ source: String) -> AttributedString {
        texts[source] ?? AttributedString(source)
    }

    private mutating func add(_ blocks: [MarkdownBlock]) {
        for block in blocks {
            switch block {
            case let .heading(_, text, _), let .paragraph(text):
                add(text)
            case let .quote(inner):
                add(inner)
            case let .list(list):
                list.items.forEach { add($0.blocks) }
            case let .table(table):
                (table.header + table.rows.joined()).forEach { add($0) }
            case .images, .code, .rule:
                break
            }
        }
    }

    private mutating func add(_ source: String) {
        if texts[source] == nil {
            texts[source] = MarkdownInlineText.parsed(source)
        }
    }
}
