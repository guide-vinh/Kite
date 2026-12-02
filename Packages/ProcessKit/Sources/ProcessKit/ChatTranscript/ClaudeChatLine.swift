/// One decoded line of a Claude Code transcript for the Chat view (design §3). This is the **content** decoder: it
/// reads message text, tool inputs and results, and is used only for the tab whose Chat view is open (ADR 2026-12-02).
/// The facts reader keeps its own content-free `ClaudeTranscriptEntry`. Every field is lenient.
struct ClaudeChatLine: Decodable, Sendable {
    let type: String?
    let subtype: String?
    let uuid: String?
    let parentUuid: String?
    let isSidechain: Bool
    let isMeta: Bool
    let isCompactSummary: Bool
    let isApiErrorMessage: Bool
    let message: ClaudeChatMessage?
    /// A `system` line's text (local command, informational, API error).
    let content: String?
    /// A `turn_duration` line's duration.
    let durationMs: Int?
    /// Only the two fields the view uses (Edit's patch, Bash's interruption).
    let toolUseResult: ClaudeChatToolUseResult?
    /// Title records: `ai-title`, `custom-title`, and the older `summary`.
    let aiTitle: String?
    let customTitle: String?
    let summary: String?

    enum CodingKeys: String, CodingKey {
        case type, subtype, uuid, parentUuid, isSidechain, isMeta, isCompactSummary, isApiErrorMessage, message
        case content, durationMs, toolUseResult, aiTitle, customTitle, summary
    }

    init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        type = container.lenient(String.self, forKey: .type)
        subtype = container.lenient(String.self, forKey: .subtype)
        uuid = container.lenient(String.self, forKey: .uuid)
        parentUuid = container.lenient(String.self, forKey: .parentUuid)
        isSidechain = container.lenient(Bool.self, forKey: .isSidechain) ?? false
        isMeta = container.lenient(Bool.self, forKey: .isMeta) ?? false
        isCompactSummary = container.lenient(Bool.self, forKey: .isCompactSummary) ?? false
        isApiErrorMessage = container.lenient(Bool.self, forKey: .isApiErrorMessage) ?? false
        message = container.lenient(ClaudeChatMessage.self, forKey: .message)
        content = container.lenient(String.self, forKey: .content)
        durationMs = container.lenient(Int.self, forKey: .durationMs)
        toolUseResult = container.lenient(ClaudeChatToolUseResult.self, forKey: .toolUseResult)
        aiTitle = container.lenient(String.self, forKey: .aiTitle)
        customTitle = container.lenient(String.self, forKey: .customTitle)
        summary = container.lenient(String.self, forKey: .summary)
    }
}
