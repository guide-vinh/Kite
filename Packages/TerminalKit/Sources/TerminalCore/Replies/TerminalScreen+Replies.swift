import Foundation

/// The reply buffer of a screen (brief T7 item 4, TE-SEC-06).
public extension TerminalScreen {
    /// The replies waiting for the PTY, in order; empties the buffer.
    mutating func takeReplies() -> [UInt8] {
        host.replies.take()
    }

    /// Replies dropped because the pending buffer (`TerminalLimits.maxPendingReplyBytes`) was full.
    var droppedReplyCount: Int {
        host.replies.droppedCount
    }

    /// Queues `reply` for the PTY (dropped whole and counted when the buffer is full).
    internal mutating func sendReply(_ reply: [UInt8]) {
        host.replies.append(reply)
    }
}
