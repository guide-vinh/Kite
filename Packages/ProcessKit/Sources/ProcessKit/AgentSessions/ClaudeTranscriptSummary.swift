import Foundation

/// What a Claude Code transcript tail says (step 52): the facts of the last main-thread usage, the open tool call,
/// whether the session ended on an API error, and the newest entry time.
struct ClaudeTranscriptSummary: Sendable, Equatable {
    /// Context in use after the last assistant response that is neither synthetic nor a sidechain; `nil` when the
    /// tail holds none.
    var contextTokens: Int?
    /// That response's model id.
    var model: String?
    /// The last `tool_use` name without a later `tool_result`.
    var currentTool: String?
    /// The last main entry is an API error (`isApiErrorMessage` or `system/api_error`) and no reply came after it.
    var failed = false
    var lastActivity: Date?
    /// When the last API response arrived: the newest assistant entry with a usage, neither synthetic nor an error.
    var lastResponse: Date?

    /// Whether the tail held an assistant usage line (the tail reader grows the tail until it does).
    var hasUsage: Bool {
        contextTokens != nil
    }
}
