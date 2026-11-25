import Foundation

/// A rollout's first line, `session_meta`: the session's folder and when it started (step 52), and its id (G4).
struct CodexSessionMeta: Sendable, Equatable {
    let cwd: String
    let startedAt: Date
    /// The session's id; `nil` when missing or not a safe id (`ClaudeProjectFolder.isSafeSessionID`'s rule).
    let id: String?

    init(cwd: String, startedAt: Date, id: String? = nil) {
        self.cwd = cwd
        self.startedAt = startedAt
        self.id = id
    }

    /// The meta of the first line of `head` (the start of a rollout file); `nil` when that line is not whole within
    /// `head`, is not `session_meta`, or lacks the folder or a start time (the payload's, else the line's).
    init?(head: Data) {
        guard let end = head.firstIndex(of: UInt8(ascii: "\n")) else {
            return nil
        }
        let decoding = JSONLinesDecoding<CodexRolloutLine>(head[head.startIndex ..< end], dropsFirstLine: false)
        guard let line = decoding.entries.first, line.type == CodexRolloutLine.sessionMetaType,
              let cwd = line.payload?.cwd,
              let startedAt = line.payload?.timestamp?.date ?? line.timestamp?.date
        else {
            return nil
        }
        self.cwd = cwd
        self.startedAt = startedAt
        id = line.payload?.id.flatMap { ClaudeProjectFolder.isSafeSessionID($0) ? $0 : nil }
    }
}
