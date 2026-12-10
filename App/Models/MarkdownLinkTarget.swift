import Foundation

/// What clicking a link in the Markdown preview does (`MarkdownLinkRouter`).
enum MarkdownLinkTarget: Equatable, Sendable {
    /// A file inside the project: opened in Kite.
    case file(URL)
    /// `#heading`: scrolls the preview to that heading's anchor.
    case anchor(String)
    /// `http`, `https` or `mailto`: asks first, then the system opens it.
    case external(URL)
    /// Any other scheme, or a file outside the project: nothing happens.
    case ignored
}
