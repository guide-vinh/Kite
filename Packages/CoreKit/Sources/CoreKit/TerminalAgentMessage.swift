/// The text of a desktop notification a program sent (OSC 9 text or OSC 777 `notify`), already sanitized and capped
/// like a title (NFR-SEC-11): no control or bidi scalars, whitespace runs collapsed, at most the title length. Never
/// logged.
public struct TerminalAgentMessage: Sendable, Equatable {
    /// OSC 777's title; `nil` for OSC 9, or when the title was empty.
    public let title: String?
    /// The body; may be empty (the program sent no text).
    public let body: String

    public init(title: String?, body: String) {
        self.title = title
        self.body = body
    }
}
