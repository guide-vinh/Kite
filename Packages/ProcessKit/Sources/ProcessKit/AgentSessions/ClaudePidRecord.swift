import CoreKit

/// Claude Code's `sessions/<pid>.json`, the D1 fields only (DECISIONS 2026-11-21): every other key of the file is
/// left undecoded.
struct ClaudePidRecord: Decodable, Sendable, Equatable {
    let sessionId: String
    let cwd: String
    let startedAt: AgentRecordedTime
    /// `busy`, `idle`, `shell` or `waiting`.
    let status: String?
    /// Why it waits, e.g. `permission prompt`.
    let waitingFor: String?
    let statusUpdatedAt: AgentRecordedTime?
    /// RCRESUME2: Remote Control as the same file says (`ClaudeSessionRemoteControlParser`), set by the locator from
    /// the bytes it decoded; not a coding key, so its shape can never make the record itself unreadable.
    var remoteControl: AgentSessionRemoteControl?

    enum CodingKeys: String, CodingKey, CaseIterable {
        case sessionId
        case cwd
        case startedAt
        case status
        case waitingFor
        case statusUpdatedAt
    }
}
