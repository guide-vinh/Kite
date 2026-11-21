import Foundation

/// A rollout's first line, `session_meta`: the session's folder and when it started (step 52).
struct CodexSessionMeta: Sendable, Equatable {
    let cwd: String
    let startedAt: Date

    init(cwd: String, startedAt: Date) {
        self.cwd = cwd
        self.startedAt = startedAt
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
    }
}
