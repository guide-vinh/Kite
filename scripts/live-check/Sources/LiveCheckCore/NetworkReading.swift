import Foundation

/// One network sample of the copy's process tree (`lsof -nP -a -p <pid,…> -i`, `NetworkTargets`): the internet
/// sockets they hold, or why the sample could not be read. Its text goes onto the result line: `network: none` or the
/// socket summaries.
public enum NetworkReading: Sendable, Equatable {
    case sockets([NetworkSocket])
    case unreadable(String)

    public static let prefix = "network: "
    /// `lsof` exits with this status when nothing matched (no socket).
    static let nothingMatchedStatus: Int32 = 1

    /// Status 0 or 1 is a reading; anything else is unreadable. Status 1 means "something asked for was not found":
    /// no socket at all, or (several PIDs, `NetworkTargets`) a process that ended between `ps` and `lsof` while the
    /// others' sockets are still listed, so the listed sockets count.
    public static func from(status: Int32, output: String, errorOutput: String) -> NetworkReading {
        let sockets = LsofNetworkParser.parse(output)
        if status == 0 || status == nothingMatchedStatus {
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
