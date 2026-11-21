/// One content block of a transcript message: its kind, and for tool calls the tool's name and the ids that link a
/// `tool_use` to its `tool_result`. A block's `text`, `input`, `thinking` and `content` are never declared.
struct ClaudeContentBlock: Decodable, Sendable, Equatable {
    /// `text`, `thinking`, `tool_use`, `tool_result`, …
    let type: String?
    /// A `tool_use` block's tool name, e.g. `Bash`.
    let name: String?
    /// A `tool_use` block's id.
    let id: String?
    /// A `tool_result` block's link to its `tool_use`.
    let toolUseId: String?

    enum CodingKeys: String, CodingKey, CaseIterable {
        case type
        case name
        case id
        case toolUseId = "tool_use_id"
    }

    static let toolUseType = "tool_use"
    static let toolResultType = "tool_result"
}
