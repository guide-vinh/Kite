import Foundation

/// Reply bytes waiting for the PTY, in order, at most `capacity` bytes (TE-SEC-06). A reply that does not fit is
/// dropped whole (never cut, so the program never sees half a reply) and counted. Public so the host's reply backlog
/// before the PTY writer is attached keeps the same cap (`KiteOutputPump`, brief T18 fix round 1).
public struct TerminalReplyBuffer: Sendable, Equatable {
    public let capacity: Int
    public private(set) var bytes: [UInt8] = []
    /// Replies dropped because they did not fit.
    public private(set) var droppedCount = 0

    public init(capacity: Int = TerminalLimits.maxPendingReplyBytes) {
        self.capacity = capacity
    }

    public mutating func append(_ reply: [UInt8]) {
        guard reply.count <= capacity - bytes.count else {
            droppedCount += 1
            return
        }
        bytes += reply
    }

    /// The pending bytes; empties the buffer (the dropped count is kept).
    public mutating func take() -> [UInt8] {
        defer { bytes = [] }
        return bytes
    }
}
