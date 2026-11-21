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

    enum CodingKeys: String, CodingKey, CaseIterable {
        case sessionId
        case cwd
        case startedAt
        case status
        case waitingFor
        case statusUpdatedAt
    }
}
