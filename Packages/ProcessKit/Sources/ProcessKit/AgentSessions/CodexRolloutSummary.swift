import Foundation

/// What a Codex rollout tail says (step 52), folded from its lines oldest first. Pure.
struct CodexRolloutSummary: Sendable, Equatable {
    /// `last_token_usage.total_tokens` of the last `token_count` event with usage.
    var contextTokens: Int?
    /// That event's `model_context_window`.
    var windowTokens: Int?
    /// The last `turn_context` model.
    var model: String?
    var lastActivity: Date?

    var hasTokenCount: Bool {
        contextTokens != nil
    }

    init(lines: [CodexRolloutLine]) {
        for line in lines {
            add(line)
        }
    }

    private mutating func add(_ line: CodexRolloutLine) {
        if let time = line.timestamp?.date, time > (lastActivity ?? .distantPast) {
            lastActivity = time
        }
        switch line.type {
        case CodexRolloutLine.turnContextType:
            if let model = line.payload?.model {
                self.model = model
            }
        case CodexRolloutLine.eventType where line.payload?.type == CodexRolloutLine.tokenCountEvent:
            if let info = line.payload?.info, let total = info.lastTokenUsage?.totalTokens {
                contextTokens = total
                windowTokens = info.modelContextWindow
            }
        default:
            break
        }
    }
}
