/// One row of a session's Chat view (CHATVIEW): what the transcript said, without pixels or full tool output (those
/// are read on demand through `ChatTranscriptReading`). The `id` comes from the transcript (a line's uuid, a message
/// id, a tool_use id), so it stays the same when the file is read again.
public struct ChatItem: Identifiable, Sendable, Equatable {
    public let id: String
    public var kind: ChatItemKind

    public init(id: String, kind: ChatItemKind) {
        self.id = id
        self.kind = kind
    }
}
