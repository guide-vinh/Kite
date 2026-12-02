import Foundation

/// An assistant text with its file mentions made links (CHATVIEW, design §5): each inline code span (`` `path:line` ``)
/// that names an existing file under the tab's folder becomes a Markdown link to `ChatLinkedMarkdown.scheme`, so the
/// preview's blocks draw it as a link and a click opens Kite's editor. Code blocks are left alone. `imageFiles` are
/// the linked files that are images, shown as thumbnails under the text.
struct ChatLinkedMarkdown: Equatable, Sendable {
    /// The URL scheme of a file link; the rest of the URL is the percent-encoded path text as written.
    static let scheme = "kite-chat-file"

    let markdown: String
    /// The links by the path text as written in the code span.
    let links: [String: ChatFileLink]
    let imageFiles: [URL]

    /// `markdown` with its resolvable code spans linked, checking at most `limit` candidates.
    static func make(_ markdown: String, resolver: ChatFileLinkResolver, limit: Int) -> ChatLinkedMarkdown {
        var budget = limit
        var links: [String: ChatFileLink] = [:]
        var images: [URL] = []
        var inFence = false
        let lines = markdown.split(separator: "\n", omittingEmptySubsequences: false).map { line -> String in
            let text = String(line)
            if ChatMarkdownSpans.isFence(text) {
                inFence.toggle()
                return text
            }
            guard !inFence else {
                return text
            }
            return ChatMarkdownSpans.replacingCodeSpans(in: text) { span in
                guard budget > 0 else {
                    return nil
                }
                budget -= 1
                guard let link = resolver.link(for: span) else {
                    return nil
                }
                links[span] = link
                if ChatImageFileTypes.isImage(link.url), !images.contains(link.url) {
                    images.append(link.url)
                }
                return "[`\(span)`](\(url(for: span)))"
            }
        }
        return ChatLinkedMarkdown(markdown: lines.joined(separator: "\n"), links: links, imageFiles: images)
    }

    /// The link destination for a path as written.
    static func url(for text: String) -> String {
        let encoded = text.addingPercentEncoding(withAllowedCharacters: .alphanumerics) ?? ""
        return "\(scheme):\(encoded)"
    }

    /// The path text a link destination of `scheme` carries; nil for any other URL.
    static func pathText(of url: URL) -> String? {
        guard url.scheme == scheme else {
            return nil
        }
        let raw = url.absoluteString.dropFirst(scheme.count + 1)
        return String(raw).removingPercentEncoding
    }
}
