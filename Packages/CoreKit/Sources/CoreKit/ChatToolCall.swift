/// A tool call of the agent and its result, as one row.
public struct ChatToolCall: Sendable, Equatable {
    /// The `tool_use` id that links the call to its result.
    public let id: String
    /// The tool's name, e.g. `Bash`, `Edit`.
    public let name: String
    /// One line from the input: a file path, a command, a pattern, a URL or a description.
    public let summary: String
    /// Where the call's `tool_use` block is, so its whole input can be read on demand
    /// (`ChatTranscriptReading.toolInputText`); nil when it is not known.
    public let inputRef: ChatContentRef?
    public var status: ChatToolCallStatus
    /// The start of the result text, capped by named limits.
    public var resultPreview: String?
    /// Where the whole result text is, when `resultPreview` is shorter than it
    /// (`ChatTranscriptReading.toolResultText`).
    public var resultRef: ChatContentRef?
    /// Images in the result (references only).
    public var images: [ChatImageRef]
    /// The change an `Edit` made, from its structured patch.
    public var editPatch: ChatEditPatch?

    public init(
        id: String,
        name: String,
        summary: String,
        inputRef: ChatContentRef? = nil,
        status: ChatToolCallStatus = .running,
        resultPreview: String? = nil,
        resultRef: ChatContentRef? = nil,
        images: [ChatImageRef] = [],
        editPatch: ChatEditPatch? = nil
    ) {
        self.id = id
        self.name = name
        self.summary = summary
        self.inputRef = inputRef
        self.status = status
        self.resultPreview = resultPreview
        self.resultRef = resultRef
        self.images = images
        self.editPatch = editPatch
    }
}
