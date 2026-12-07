import Foundation

/// Folds transcript entries, oldest first, into a `ClaudeTranscriptSummary` (step 52). Pure.
///
/// - Sidechain entries (subagents) are skipped; Kite reads only the main file, so this is a defensive check.
/// - Context and model come from the last `assistant` line with a usage whose model is not `<synthetic>`.
/// - A `tool_use` stays open until a `tool_result` with its id; the last open one is the current tool.
/// - The session failed when an API error is the last main entry: no assistant reply and no user line after it.
struct ClaudeTranscriptSummarizer {
    static let assistantType = "assistant"
    static let userType = "user"
    static let systemType = "system"
    static let apiErrorSubtype = "api_error"
    static let syntheticModel = "<synthetic>"

    private(set) var summary = ClaudeTranscriptSummary()
    private var openTools: [(id: String, name: String)] = []

    static func summary(of entries: [ClaudeTranscriptEntry]) -> ClaudeTranscriptSummary {
        var summarizer = ClaudeTranscriptSummarizer()
        for entry in entries {
            summarizer.add(entry)
        }
        return summarizer.summary
    }

    mutating func add(_ entry: ClaudeTranscriptEntry) {
        guard entry.isSidechain != true else {
            return
        }
        if let time = entry.timestamp?.date, time > (summary.lastActivity ?? .distantPast) {
            summary.lastActivity = time
        }
        if Self.isAPIError(entry) {
            summary.failed = true
            return
        }
        switch entry.type {
        case Self.assistantType:
            summary.failed = false
            addAssistant(entry.message, at: entry.timestamp?.date)
        case Self.userType:
            summary.failed = false
            closeTools(entry.message?.content?.blocks ?? [])
        default:
            break
        }
        summary.currentTool = openTools.last?.name
    }

    private static func isAPIError(_ entry: ClaudeTranscriptEntry) -> Bool {
        entry.isApiErrorMessage == true || (entry.type == systemType && entry.subtype == apiErrorSubtype)
    }

    private mutating func addAssistant(_ message: ClaudeTranscriptMessage?, at time: Date?) {
        guard let message, message.model != Self.syntheticModel else {
            return
        }
        if let usage = message.usage {
            summary.contextTokens = usage.contextTokens
            summary.model = message.model
            if let time, time > (summary.lastResponse ?? .distantPast) {
                summary.lastResponse = time
            }
        }
        for block in message.content?.blocks ?? [] where block.type == ClaudeContentBlock.toolUseType {
            if let id = block.id, let name = block.name, !openTools.contains(where: { $0.id == id }) {
                openTools.append((id, name))
            }
        }
    }

    private mutating func closeTools(_ blocks: [ClaudeContentBlock]) {
        let results = Set(blocks.filter { $0.type == ClaudeContentBlock.toolResultType }.compactMap(\.toolUseId))
        openTools.removeAll { results.contains($0.id) }
    }
}
