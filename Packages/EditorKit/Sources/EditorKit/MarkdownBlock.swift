/// One block of a Markdown document, as the preview shows it (`MarkdownBlockParser`). Text inside a block is still
/// inline Markdown (emphasis, code spans, links): the preview renders it with inline-only syntax. Raw HTML is never
/// interpreted: an HTML block is a paragraph of its literal text.
public indirect enum MarkdownBlock: Sendable, Equatable {
    /// `#`…`######` or a setext underline. `anchor` is the heading's GitHub-style slug, unique in the document
    /// (`MarkdownHeadingSlugger`), so `#anchor` links can scroll to it.
    case heading(level: Int, text: String, anchor: String)
    /// Lines joined by spaces; a hard line break (two trailing spaces or a trailing `\`) is a `\n`.
    case paragraph(String)
    /// A paragraph made only of images (`![alt](source)`, several for a row of badges).
    case images([MarkdownImage])
    /// A fenced (with its info string's first word as `language`) or indented code block, verbatim.
    case code(language: String?, text: String)
    case quote([MarkdownBlock])
    case list(MarkdownList)
    case table(MarkdownTable)
    /// `---`, `***` or `___`.
    case rule
}
