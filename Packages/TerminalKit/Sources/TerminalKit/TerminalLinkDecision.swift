import Foundation

/// The outcome of `TerminalLinkPolicy.decide(link:isCommandClick:)`.
public enum TerminalLinkDecision: Sendable, Equatable {
    /// Open this URL.
    case open(URL)
    /// Do nothing.
    case ignore(TerminalLinkIgnoreReason)
}
