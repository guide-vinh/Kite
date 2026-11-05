import Foundation

/// Why `HyperlinkOpenPolicy` ignored a click (safe to log: it never holds the link).
public enum HyperlinkIgnoreReason: Sendable, Equatable {
    /// The click was not a ⌘-click.
    case notCommandClick
    /// The link is longer than `TerminalLimits.maxHyperlinkURIBytes` UTF-8 bytes.
    case tooLong
    /// The link holds whitespace, a control or a format character.
    case characters
    /// `URLComponents` cannot parse it, it has no scheme, or no URL can be made from it.
    case malformed
    /// A scheme other than `http`, `https` and `file`.
    case scheme
    /// A web link without a host, or a `file` link to another machine.
    case host
    /// A `file` link whose path is not absolute, does not percent-decode to UTF-8, or holds a control character.
    case path
}
