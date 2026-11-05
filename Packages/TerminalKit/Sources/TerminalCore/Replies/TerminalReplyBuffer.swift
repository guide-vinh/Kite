import Foundation

/// Reply bytes waiting for the PTY, in order, at most `capacity` bytes (TE-SEC-06). A reply that does not fit is
/// dropped whole (never cut, so the program never sees half a reply) and counted.
struct TerminalReplyBuffer: Sendable, Equatable {
    let capacity: Int
    private(set) var bytes: [UInt8] = []
    /// Replies dropped because they did not fit.
    private(set) var droppedCount = 0

    init(capacity: Int = TerminalLimits.maxPendingReplyBytes) {
        self.capacity = capacity
    }

    mutating func append(_ reply: [UInt8]) {
        guard reply.count <= capacity - bytes.count else {
            droppedCount += 1
            return
        }
        bytes += reply
    }

    /// The pending bytes; empties the buffer (the dropped count is kept).
    mutating func take() -> [UInt8] {
        defer { bytes = [] }
        return bytes
    }
}
