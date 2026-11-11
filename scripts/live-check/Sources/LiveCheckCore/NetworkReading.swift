import Foundation

/// One network sample of the copy's PID (`lsof -nP -a -p <pid> -i`): the internet sockets it holds, or why the
/// sample could not be read. Its text goes onto the result line: `network: none` or the socket summaries.
public enum NetworkReading: Sendable, Equatable {
    case sockets([NetworkSocket])
    case unreadable(String)

    public static let prefix = "network: "
    /// `lsof` exits with this status when nothing matched (no socket).
    static let nothingMatchedStatus: Int32 = 1

    /// Status 0, or status 1 with no socket lines ("nothing matched"), is a reading; anything else is unreadable.
    public static func from(status: Int32, output: String, errorOutput: String) -> NetworkReading {
        let sockets = LsofNetworkParser.parse(output)
        if status == 0 || (status == nothingMatchedStatus && sockets.isEmpty) {
            return .sockets(sockets)
        }
        let reason = errorOutput.trimmingCharacters(in: .whitespacesAndNewlines)
        return .unreadable("lsof exit \(status)" + (reason.isEmpty ? "" : ": \(reason)"))
    }

    public var sockets: [NetworkSocket] {
        if case let .sockets(list) = self {
            return list
        }
        return []
    }

    public var hasSockets: Bool {
        !sockets.isEmpty
    }

    public var isUnreadable: Bool {
        if case .unreadable = self {
            return true
        }
        return false
    }

    /// `network: none`, `network: TCP 1.2.3.4:443 (ESTABLISHED); …` or `network: unreadable (…)`.
    public var summary: String {
        switch self {
        case let .sockets(list) where list.isEmpty:
            Self.prefix + "none"
        case let .sockets(list):
            Self.prefix + list.map(\.summary).joined(separator: "; ")
        case let .unreadable(reason):
            Self.prefix + "unreadable (\(reason))"
        }
    }
}
