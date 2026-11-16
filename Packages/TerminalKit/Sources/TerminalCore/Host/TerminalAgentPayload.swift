/// An OSC 9 or OSC 777 payload the screen queued for the host (step 50 A3): the command number and the bytes after
/// its `;`, unparsed.
public struct TerminalAgentPayload: Sendable, Equatable {
    public let number: Int
    public let bytes: [UInt8]

    public init(number: Int, bytes: [UInt8]) {
        self.number = number
        self.bytes = bytes
    }
}
