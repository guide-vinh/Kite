/// Why `TerminalLinkPolicy` refused to open a link. Safe to log: it never contains the link itself.
public enum TerminalLinkIgnoreReason: Sendable, Equatable {
    /// Not a ⌘-click (plain click, programmatic call, or no current mouse-up event).
    case notCommandClick
    /// The link is empty.
    case empty
    /// The link is longer than `TerminalKitLimits.maxLinkLength` UTF-8 bytes.
    case tooLong
    /// The link contains whitespace or a control character.
    case invalidCharacter
    /// The link has no URL scheme (a bare path or host).
    case missingScheme
    /// The scheme is not `http` or `https` (for example `file`, `javascript`, `data`, `mailto`, app schemes).
    case unsupportedScheme
    /// An `http` / `https` link without a host.
    case missingHost
    /// The link could not be parsed as a URL.
    case malformed
}
