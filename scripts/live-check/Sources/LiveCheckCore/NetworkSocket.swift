import Foundation

/// One internet socket of the copy, from one `lsof -nP -a -p <pid> -i` line: protocol (`TCP` / `UDP`), the local
/// address, the remote address when connected, and the TCP state. Only the remote host/port goes into texts.
public struct NetworkSocket: Sendable, Equatable {
    public let proto: String
    public let local: String
    public let remote: String?
    public let state: String?

    public init(proto: String, local: String, remote: String?, state: String?) {
        self.proto = proto
        self.local = local
        self.remote = remote
        self.state = state
    }

    /// `TCP 140.82.112.3:443 (ESTABLISHED)`, or `UDP *:5353 (no remote; local)` for an unconnected socket.
    public var summary: String {
        let state = state.map { " (\($0))" } ?? ""
        guard let remote else {
            return "\(proto) \(local) (no remote; local)\(state)"
        }
        return "\(proto) \(remote)\(state)"
    }
}
