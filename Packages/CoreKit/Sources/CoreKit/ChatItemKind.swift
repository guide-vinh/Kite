/// What a `ChatItem` shows.
public enum ChatItemKind: Sendable, Equatable {
    /// A prompt the user typed or pasted, with its pasted images (references only).
    case userPrompt(text: String, images: [ChatImageRef])
    /// The agent's answer text, Markdown. Consecutive text blocks of one message are one item.
    case assistantText(markdown: String)
    /// The agent's thinking: its length only, never its text. `isRedacted` when the transcript holds no text for it.
    case thinking(characterCount: Int, isRedacted: Bool)
    /// A tool the agent called, with its result once it is in the transcript.
    case toolCall(ChatToolCall)
    /// The conversation was compacted here; `summary` is the summary Claude Code continued from, once read.
    case compactBoundary(summary: String?)
    /// A note from Claude Code itself: a local slash command and its output, a turn's duration, information.
    case systemNote(kind: ChatSystemNoteKind, text: String?)
    /// The API answered with an error.
    case apiError(text: String)
    /// A record or block of a type this version of Kite does not know.
    case unsupported(type: String)
}
