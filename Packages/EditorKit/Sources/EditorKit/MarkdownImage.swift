/// An image reference of a Markdown document: what `![alt](source "title")` says. Nothing is loaded by the parser;
/// the preview decides whether `source` may be shown (only local files inside the project).
public struct MarkdownImage: Sendable, Equatable {
    public let alt: String
    /// The destination as written (a relative path, a `file:` URL, or a remote URL that is never loaded).
    public let source: String
    public let title: String?

    public init(alt: String, source: String, title: String? = nil) {
        self.alt = alt
        self.source = source
        self.title = title
    }
}
